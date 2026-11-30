-- =====================================================================
-- FLOTIQ — Migración 003: cobranza simplificada (Pagado / No pagado)
--   * Se elimina el paso "Facturado": un servicio finalizado queda
--     PENDIENTE (no pagado) o PAGADO. Los FACTURADO existentes pasan a PENDIENTE.
--   * El cliente puede marcar "Ya pagué" (con N.º de operación opcional);
--     el administrador lo ve en Cobranzas y puede marcarlo o revertirlo.
--   * Columnas de trazabilidad del pago en "Reserva"; fn_reporteservicios
--     devuelve además FechaPago, ReferenciaPago, PagoRegistradoPor, RolPago.
--
-- Solo para bases creadas ANTES de esta migración (01_schema.sql ya la
-- incluye). Es idempotente.
--   psql -U postgres -d flotiq -v ON_ERROR_STOP=1 -f migraciones/003_pago_simple.sql
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "FechaPago" timestamp(6) without time zone;
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "ReferenciaPago" character varying(100);
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "PagoRegistradoPor" integer;
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "RolPago" character varying(20);

UPDATE public."Reserva" SET "EstadoAdministrativo" = 'PENDIENTE' WHERE "EstadoAdministrativo" = 'FACTURADO';

--
-- Marca un servicio finalizado como pagado o no pagado.
--   _IdCliente: el cliente autenticado (NULL si lo hace el administrador).
--   Un cliente solo puede marcar como pagados sus propios servicios; solo el
--   administrador puede volver a "No pagado".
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

    IF v_EstadoOp <> 'FINALIZADO' THEN
        _Mensaje := 'Solo se puede registrar el pago de un servicio finalizado.';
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

DROP FUNCTION IF EXISTS public.fn_pagoreserva(integer, integer);

--
-- Datos del pago de un servicio (para el detalle del cliente y del administrador).
--
CREATE OR REPLACE FUNCTION public.fn_pagoreserva(_idreserva integer, _idcliente integer DEFAULT NULL::integer) RETURNS TABLE("IdReserva" integer, "EstadoOperacion" character varying, "Pagado" boolean, "FechaPago" timestamp without time zone, "ReferenciaPago" character varying, "PagoRegistradoPor" text, "RolPago" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r."Id", r."EstadoOperacion", r."EstadoAdministrativo" = 'PAGADO', r."FechaPago", r."ReferenciaPago",
           CASE WHEN u."Id" IS NOT NULL THEN (u."Nombres" || ' ' || u."Apellidos")::TEXT END,
           r."RolPago"
    FROM   "Reserva" r
    LEFT JOIN "Usuario" u ON u."Id" = r."PagoRegistradoPor"
    WHERE  r."Id" = _IdReserva
      AND  r."Estado" = 'ACTIVO'
      AND  (_IdCliente IS NULL OR r."IdCliente" = _IdCliente);
END;
$$;

DROP FUNCTION IF EXISTS public.fn_reporteservicios(integer, integer, date, date, character varying, character varying, character varying, character varying, integer, integer);
DROP FUNCTION IF EXISTS public.fn_reporteservicios(integer, integer, date, date, character varying, character varying, character varying, character varying, integer, integer, character varying);

CREATE OR REPLACE FUNCTION public.fn_reporteservicios(_id integer DEFAULT NULL::integer, _idcliente integer DEFAULT NULL::integer, _fechadesde date DEFAULT NULL::date, _fechahasta date DEFAULT NULL::date, _estadooperacion character varying DEFAULT NULL::character varying, _estadoadministrativo character varying DEFAULT NULL::character varying, _codigo character varying DEFAULT NULL::character varying, _empresa character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer) RETURNS TABLE("Id" integer, "Cliente" text, "Costo" numeric, "Origen" text, "Destino" text, "DistanciaKm" numeric, "Fecha" text, "Hora" text, "TiempoMin" integer, "Bloques" integer, "CapacidadRequerida" integer, "Operador" text, "CodigoUnidad" text, "Estado" text, "EstadoAdministrativo" text, "FechaCompleta" text, "UnidadDetalle" text, "MotivoCancelacion" text, "CanceladoPor" text, "FechaCorta" text, "FechaPago" text, "ReferenciaPago" text, "PagoRegistradoPor" text, "RolPago" text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT --DISTINCT ON (r."Id")
        r."Id",
        c."Empresa"::TEXT,
        ((r."CostoKm" * r."DistanciaKm" + r."CostoBase") * fn_factorcobro(r."CapacidadRequerida"))::DECIMAL(10,2),
        r."DireccionOrigen",
        r."DireccionDestino",
        r."DistanciaKm",
        TO_CHAR(r."FechaServicio", 'YYYY-MM-DD')::TEXT,
        TO_CHAR(r."HoraInicio", 'HH24:MI')::TEXT,
        r."TiempoEstimado"::INT,
        r."NroBloques"::INT,
        r."CapacidadRequerida"::INT,
        CASE WHEN o."Id" IS NOT NULL
             THEN (u_o."Nombres" || ' ' || u_o."Apellidos")::TEXT
             ELSE NULL END,
        CASE WHEN g."Id" IS NOT NULL
             THEN g."Codigo"::TEXT
             ELSE NULL END,
        CASE r."EstadoOperacion"
             WHEN 'FINALIZADO' THEN 'Finalizado'
             WHEN 'CANCELADO'  THEN 'Cancelado'
             ELSE r."EstadoOperacion"
        END::TEXT,
        INITCAP(LOWER(r."EstadoAdministrativo"))::TEXT,
        -- FechaCompleta: '15 feb 2024, 09:30' con mes en español
        (TO_CHAR(r."FechaServicio", 'DD') || ' ' ||
         CASE EXTRACT(MONTH FROM r."FechaServicio")::INT
             WHEN 1  THEN 'ene' WHEN 2  THEN 'feb' WHEN 3  THEN 'mar'
             WHEN 4  THEN 'abr' WHEN 5  THEN 'may' WHEN 6  THEN 'jun'
             WHEN 7  THEN 'jul' WHEN 8  THEN 'ago' WHEN 9  THEN 'sep'
             WHEN 10 THEN 'oct' WHEN 11 THEN 'nov' WHEN 12 THEN 'dic'
         END || ' ' ||
         TO_CHAR(r."FechaServicio", 'YYYY') || ', ' ||
         TO_CHAR(r."HoraInicio", 'HH24:MI'))::TEXT,
        CASE WHEN g."Id" IS NOT NULL
             THEN (g."Codigo" || ' (Cap. ' || g."Capacidad" || ')')::TEXT
             ELSE '—'::TEXT
        END,
        r."MotivoCancelacion"::TEXT,
        CASE WHEN r."EstadoOperacion" = 'CANCELADO' AND u_a."Id" IS NOT NULL
             THEN (u_a."Nombres" || ' ' || u_a."Apellidos")::TEXT
             ELSE NULL END,
        TO_CHAR(r."FechaServicio", 'DD/MM/YYYY')::TEXT,
        TO_CHAR(r."FechaPago", 'DD/MM/YYYY HH24:MI')::TEXT,
        r."ReferenciaPago"::TEXT,
        CASE WHEN u_p."Id" IS NOT NULL
             THEN (u_p."Nombres" || ' ' || u_p."Apellidos")::TEXT
             ELSE NULL END,
        r."RolPago"::TEXT
    FROM   "Reserva"  r
    JOIN   "Cliente"  c   ON c."Id"      = r."IdCliente"
    LEFT JOIN "Unidad"     g   ON g."Id"   = r."IdUnidad"
    LEFT JOIN "Operador" o   ON o."Id"   = r."IdOperador"
    LEFT JOIN "Usuario"  u_o ON u_o."Id" = o."IdUsuario"
    LEFT JOIN "Usuario"  u_a ON u_a."Id" = r."ActualizadoPor"
    LEFT JOIN "Usuario"  u_p ON u_p."Id" = r."PagoRegistradoPor"
    WHERE
      r."Estado" = 'ACTIVO'
      AND r."EstadoOperacion" IN ('FINALIZADO', 'CANCELADO')
      AND  (_IdCliente            IS NULL OR r."IdCliente"          = _IdCliente)
      AND  (_FechaDesde           IS NULL OR r."FechaServicio"      >= _FechaDesde)
      AND  (_FechaHasta           IS NULL OR r."FechaServicio"      <= _FechaHasta)
      AND  (_EstadoOperacion      IS NULL OR _EstadoOperacion       = ''
            OR r."EstadoOperacion"      = UPPER(_EstadoOperacion))
      AND  (_EstadoAdministrativo IS NULL OR _EstadoAdministrativo  = ''
            OR r."EstadoAdministrativo" = UPPER(_EstadoAdministrativo))
      AND  (_Id      IS NULL OR r."Id"      = _Id)
      AND  (_Codigo   IS NULL OR _Codigo   = '' OR g."Codigo"    ILIKE '%' || _Codigo   || '%')
      AND  (_Empresa IS NULL OR _Empresa = '' OR c."Empresa"  ILIKE '%' || _Empresa || '%')
    ORDER BY r."FechaServicio" DESC, r."HoraInicio" DESC
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;

COMMIT;
