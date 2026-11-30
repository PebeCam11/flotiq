-- =====================================================================
-- FLOTIQ — Migración 004: pago anticipado
--   El pago se puede registrar en cualquier estado salvo CANCELADO
--   (antes solo al finalizar). Si un servicio pagado se cancela, el
--   administrador lo ve en Cobranzas y, tras la devolución, lo marca como
--   no pagado.
--
-- Solo para bases creadas ANTES de esta migración (01_schema.sql ya la
-- incluye). Requiere la 003. Es idempotente.
--   psql -U postgres -d flotiq -v ON_ERROR_STOP=1 -f migraciones/004_pago_anticipado.sql
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

--
-- Marca un servicio como pagado o no pagado. Se puede pagar por adelantado
-- (reservado, asignado o en curso) o al finalizar; no si está cancelado.
--   _IdCliente: el cliente autenticado (NULL si lo hace el administrador).
--   Un cliente solo puede marcar como pagados sus propios servicios; solo el
--   administrador puede volver a "No pagado" (p. ej. devolución de un
--   servicio pagado y luego cancelado).
--
CREATE OR REPLACE PROCEDURE public.sp_registrarpago(IN _idreserva integer, IN _pagado boolean, IN _referencia character varying, IN _idcliente integer, IN _usuarioid integer, IN _rol character varying, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_IdCliente INT;
    v_EstadoOp  VARCHAR;
    v_EstadoAdm VARCHAR;
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    SELECT r."IdCliente", r."EstadoOperacion", r."EstadoAdministrativo"
    INTO   v_IdCliente, v_EstadoOp, v_EstadoAdm
    FROM   "Reserva" r
    WHERE  r."Id" = _IdReserva AND r."Estado" = 'ACTIVO';

    IF NOT FOUND OR (_IdCliente IS NOT NULL AND v_IdCliente <> _IdCliente) THEN
        _Mensaje := 'El servicio no existe.';
        RETURN;
    END IF;

    IF _Pagado AND v_EstadoOp = 'CANCELADO' THEN
        _Mensaje := 'No se puede registrar el pago de un servicio cancelado.';
        RETURN;
    END IF;

    IF NOT _Pagado AND _IdCliente IS NOT NULL THEN
        _Mensaje := 'Solo el administrador puede marcar un servicio como no pagado.';
        RETURN;
    END IF;

    IF _Pagado AND v_EstadoAdm = 'PAGADO' THEN
        _Mensaje := 'El servicio ya está registrado como pagado.';
        RETURN;
    END IF;

    IF NOT _Pagado AND v_EstadoAdm <> 'PAGADO' THEN
        _Mensaje := 'El servicio ya está registrado como no pagado.';
        RETURN;
    END IF;

    UPDATE "Reserva"
    SET    "EstadoAdministrativo" = CASE WHEN _Pagado THEN 'PAGADO' ELSE 'PENDIENTE' END,
           "FechaPago"            = CASE WHEN _Pagado THEN NOW() ELSE NULL END,
           "ReferenciaPago"       = CASE WHEN _Pagado THEN NULLIF(TRIM(_Referencia), '') ELSE NULL END,
           "PagoRegistradoPor"    = CASE WHEN _Pagado THEN _UsuarioId ELSE NULL END,
           "RolPago"              = CASE WHEN _Pagado THEN UPPER(_Rol) ELSE NULL END,
           "FechaActualizacion"   = NOW(),
           "ActualizadoPor"       = _UsuarioId
    WHERE  "Id" = _IdReserva;

    _Exitoso := 1;
    _Mensaje := CASE WHEN _Pagado THEN 'Pago registrado correctamente.'
                     ELSE 'El servicio quedó como no pagado.' END;
END;
$$;

COMMIT;
