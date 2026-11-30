-- =====================================================================
-- FLOTIQ — Prueba de humo del ciclo completo de un servicio.
-- Ejecutar sobre una BD de PRUEBA ya cargada con 01, 02 y un preset:
--   psql -d flotiq_test -v ON_ERROR_STOP=1 -f tests/smoke_test.sql
-- Falla con excepción si algún paso no devuelve el resultado esperado.
-- =====================================================================

SET client_encoding = 'UTF8';

DO $$
DECLARE
    v_tipo     INT;
    v_unidad   INT;
    v_cliente  INT;
    v_opUser   INT;
    v_operador INT;
    v_timer    INT;
    v_reserva  INT;
    v_ok       INT;
    v_msg      TEXT;
    v_conf     TEXT;
    v_fecha    DATE := CURRENT_DATE + 3;
    v_nroDia   SMALLINT := (EXTRACT(DOW FROM CURRENT_DATE + 3)::INT + 1)::SMALLINT;
    v_slots    INT;
BEGIN
    -- Tipo de unidad activo con mayor capacidad
    SELECT "Id" INTO v_tipo FROM "TipoUnidad" WHERE "Estado" = 'ACTIVO' ORDER BY "CapacidadMaxima" DESC LIMIT 1;

    -- Abrir la agenda del día de prueba para ambos roles
    UPDATE "ConfiguracionHorario" SET "Estado" = 'ACTIVO', "HoraInicio" = '06:00', "HoraFinal" = '22:00'
    WHERE "NroDia" = v_nroDia;

    -- 1. Unidad
    CALL sp_creupdunidad(0, 'TST-001', 'Marca', 'Modelo', 2022::smallint, 2::smallint, (CURRENT_DATE + 365),
                         v_tipo, '{"nota":"prueba"}'::jsonb, 1, v_ok, v_msg, v_unidad);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Unidad: %', v_msg; END IF;

    -- 2. Cliente
    CALL sp_creupdcliente(0, 'cli_tst', 'HASH', 'Empresa Test', 'Contacto', '999999999', 'cli@test.com',
                          0, 0, 1, v_ok, v_msg, v_cliente);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Cliente: %', v_msg; END IF;

    -- 3. Operador + disponibilidad
    CALL sp_creupdusuario(0, 'op_tst', 'HASH', 'Ana', 'Operadora', '988888888', 'op@test.com', 'OPERADOR',
                          'LIC123', (CURRENT_DATE + 365), 1, 1, v_ok, v_msg, v_opUser);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Operador: %', v_msg; END IF;
    SELECT "Id" INTO v_operador FROM "Operador" WHERE "IdUsuario" = v_opUser;
    CALL sp_asignardispoperador(v_operador,
        '[{"NroDia":' || v_nroDia || ',"HoraInicio":"06:00","HoraFin":"22:00"}]', true, 1, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Disponibilidad: %', v_msg; END IF;

    -- 4. Horarios disponibles para el cliente
    SELECT COUNT(*) INTO v_slots FROM fn_listhorariosdisponibles(v_fecha, 'CLIENTE', 1::smallint, v_tipo);
    IF v_slots = 0 THEN RAISE EXCEPTION 'Sin horarios disponibles'; END IF;

    -- 5. Bloqueo temporal + confirmación de la reserva
    CALL sp_validarhorario(v_fecha, '10:00', '12:00', 1::smallint, v_tipo, v_cliente, NULL, 1,
        'Origen', '-12.05', '-77.04', 'Destino', '-12.10', '-77.00', 10.5, 30, 60, 60, 2, 5, 100,
        5::smallint, 'RESERVADO', 'PENDIENTE', 'ACTIVO', NOW()::timestamp, 'CLIENTE', 'DISPONIBLE',
        v_ok, v_msg, v_conf, v_timer);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Validar horario: % (%)', v_msg, v_conf; END IF;

    CALL sp_createreserva(v_timer, ARRAY[ROW('Tipo A', 'ABC-123', 'Descripción', 'Obs')::tipo_item_servicio],
                          'CLIENTE', v_ok, v_msg, v_conf, v_reserva);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Crear reserva: %', v_msg; END IF;

    -- 6. Sugerencias y asignación
    IF NOT EXISTS (SELECT 1 FROM fn_sugerirasignacion_unidades(v_reserva) WHERE "Id" = v_unidad) THEN
        RAISE EXCEPTION 'La unidad no aparece en sugerencias';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM fn_sugerirasignacion_operadores(v_reserva) WHERE "Id" = v_operador) THEN
        RAISE EXCEPTION 'El operador no aparece en sugerencias';
    END IF;
    CALL sp_asignarservicio(v_reserva, v_unidad, v_operador, 1, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Asignar: %', v_msg; END IF;

    -- 7. Ejecución y cobranza
    CALL sp_actualizarencursoreserva(v_reserva, v_opUser, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Iniciar: %', v_msg; END IF;
    -- Pago anticipado (servicio en curso) y reversión por el administrador
    CALL sp_registrarpago(v_reserva, true, 'ANT-1', v_cliente, 1, 'CLIENTE', v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Pago anticipado: %', v_msg; END IF;
    IF NOT EXISTS (SELECT 1 FROM fn_reporteservicios(v_reserva)) THEN
        RAISE EXCEPTION 'Cobranzas no lista el pago anticipado';
    END IF;
    CALL sp_registrarpago(v_reserva, false, NULL, NULL, 1, 'ADMINISTRADOR', v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Revertir pago anticipado: %', v_msg; END IF;
    CALL sp_finalizarservicio(v_reserva, v_opUser, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Finalizar: %', v_msg; END IF;
    -- El cliente no puede revertir; sí marcar como pagado. Luego el admin lo revierte y lo vuelve a marcar.
    CALL sp_registrarpago(v_reserva, false, NULL, v_cliente, 1, 'CLIENTE', v_ok, v_msg);
    IF v_ok <> 0 THEN RAISE EXCEPTION 'El cliente no debería poder revertir el pago'; END IF;
    CALL sp_registrarpago(v_reserva, true, 'OP-123', v_cliente, 1, 'CLIENTE', v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Pago (cliente): %', v_msg; END IF;
    IF NOT EXISTS (SELECT 1 FROM fn_pagoreserva(v_reserva, v_cliente) WHERE "Pagado" AND "ReferenciaPago" = 'OP-123') THEN
        RAISE EXCEPTION 'fn_pagoreserva no refleja el pago';
    END IF;
    CALL sp_registrarpago(v_reserva, false, NULL, NULL, 1, 'ADMINISTRADOR', v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Revertir pago (admin): %', v_msg; END IF;
    CALL sp_registrarpago(v_reserva, true, NULL, NULL, 1, 'ADMINISTRADOR', v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Pago (admin): %', v_msg; END IF;

    -- 7b. Devolución: un servicio finalizado no la admite
    CALL sp_solicitardevolucion(v_reserva, v_cliente, 'No vino', 1, v_ok, v_msg);
    IF v_ok <> 0 THEN RAISE EXCEPTION 'Un servicio finalizado no debería admitir devolución'; END IF;
    -- Servicio de ayer, pagado y nunca ejecutado -> solicitud, rechazo, nueva solicitud, aprobación
    UPDATE "Reserva" SET "EstadoOperacion" = 'ASIGNADO', "FechaServicio" = CURRENT_DATE - 1 WHERE "Id" = v_reserva;
    CALL sp_solicitardevolucion(v_reserva, v_cliente, 'El operador no llegó', 1, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Solicitar devolución: %', v_msg; END IF;
    CALL sp_resolverdevolucion(v_reserva, false, 'Falta sustento', 1, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Rechazar devolución: %', v_msg; END IF;
    CALL sp_solicitardevolucion(v_reserva, v_cliente, 'Adjunto evidencia', 1, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Re-solicitar devolución: %', v_msg; END IF;
    IF NOT EXISTS (SELECT 1 FROM fn_reporteservicios(_estadodevolucion => 'SOLICITADA') WHERE "Id" = v_reserva) THEN
        RAISE EXCEPTION 'fn_reporteservicios no lista la devolución solicitada';
    END IF;
    CALL sp_resolverdevolucion(v_reserva, true, 'Devuelto por transferencia', 1, v_ok, v_msg);
    IF v_ok <> 1 THEN RAISE EXCEPTION 'Aprobar devolución: %', v_msg; END IF;
    IF NOT EXISTS (SELECT 1 FROM "Reserva" WHERE "Id" = v_reserva AND "EstadoOperacion" = 'CANCELADO'
                   AND "EstadoAdministrativo" = 'PENDIENTE' AND "EstadoDevolucion" = 'APROBADA') THEN
        RAISE EXCEPTION 'La devolución aprobada no dejó el servicio cancelado y devuelto';
    END IF;
    UPDATE "Reserva" SET "EstadoOperacion" = 'FINALIZADO', "EstadoAdministrativo" = 'PAGADO', "FechaServicio" = v_fecha,
                         "EstadoDevolucion" = NULL, "MotivoDevolucion" = NULL WHERE "Id" = v_reserva;

    -- 8. Listados
    IF NOT EXISTS (SELECT 1 FROM fn_listreservas(NULL, v_reserva, NULL, NULL, NULL, NULL, NULL, NULL, 1, 10)
                   WHERE "CantidadItems" = 1 AND "TipoUnidad" IS NOT NULL) THEN
        RAISE EXCEPTION 'fn_listreservas no devuelve la reserva';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM fn_reporteservicios(v_reserva) WHERE "EstadoAdministrativo" = 'Pagado' AND "RolPago" = 'ADMINISTRADOR') THEN
        RAISE EXCEPTION 'fn_reporteservicios no devuelve la reserva';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM fn_listunidades(NULL, NULL, v_unidad) WHERE "TipoUnidad" IS NOT NULL) THEN
        RAISE EXCEPTION 'fn_listunidades no devuelve la unidad';
    END IF;
    PERFORM * FROM fn_disponibilidadunidades(v_fecha, NULL, v_tipo);
    PERFORM * FROM fn_configuracionempresa();
    PERFORM * FROM fn_listtiposunidad(NULL);

    RAISE NOTICE 'SMOKE TEST OK — reserva % (tipo %, unidad %, operador %)', v_reserva, v_tipo, v_unidad, v_operador;
END;
$$;
