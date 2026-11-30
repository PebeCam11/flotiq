-- =====================================================================
-- FLOTIQ — Migración 005: solicitudes de devolución
--   El cliente puede pedir la devolución de un servicio pagado que fue
--   cancelado o cuya fecha pasó sin completarse; el administrador la
--   aprueba (servicio cancelado + pago devuelto) o la rechaza con una
--   observación. Requiere la 003 y la 004. Idempotente.
--   psql -U postgres -d flotiq -v ON_ERROR_STOP=1 -f migraciones/005_devoluciones.sql
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "EstadoDevolucion" character varying(20);
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "MotivoDevolucion" character varying(250);
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "FechaSolicitudDevolucion" timestamp(6) without time zone;
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "ObservacionDevolucion" character varying(250);
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "FechaResolucionDevolucion" timestamp(6) without time zone;
ALTER TABLE public."Reserva" ADD COLUMN IF NOT EXISTS "DevolucionResueltaPor" integer;
ALTER TABLE public."Reserva" DROP CONSTRAINT IF EXISTS ck_reserva_estadodevolucion;
ALTER TABLE public."Reserva" ADD CONSTRAINT ck_reserva_estadodevolucion CHECK (("EstadoDevolucion" IS NULL) OR (("EstadoDevolucion")::text = ANY (ARRAY['SOLICITADA'::text, 'APROBADA'::text, 'RECHAZADA'::text])));

DROP FUNCTION IF EXISTS public.fn_pagoreserva(integer, integer);
DROP FUNCTION IF EXISTS public.fn_reporteservicios(integer, integer, date, date, character varying, character varying, character varying, character varying, integer, integer);
DROP FUNCTION IF EXISTS public.fn_reporteservicios(integer, integer, date, date, character varying, character varying, character varying, character varying, integer, integer, character varying);

CREATE OR REPLACE FUNCTION public.fn_puedesolicitardevolucion(_idreserva integer) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE((
        SELECT r."EstadoAdministrativo" = 'PAGADO'
           AND COALESCE(r."EstadoDevolucion", '') NOT IN ('SOLICITADA', 'APROBADA')
           AND (r."EstadoOperacion" = 'CANCELADO'
                OR (r."EstadoOperacion" <> 'FINALIZADO' AND r."FechaServicio" < CURRENT_DATE))
        FROM public."Reserva" r
        WHERE r."Id" = _idreserva AND r."Estado" = 'ACTIVO'), false);
$$;

CREATE OR REPLACE FUNCTION public.fn_pagoreserva(_idreserva integer, _idcliente integer DEFAULT NULL::integer) RETURNS TABLE("IdReserva" integer, "EstadoOperacion" character varying, "Pagado" boolean, "FechaPago" timestamp without time zone, "ReferenciaPago" character varying, "PagoRegistradoPor" text, "RolPago" character varying, "EstadoDevolucion" character varying, "MotivoDevolucion" character varying, "FechaSolicitudDevolucion" timestamp without time zone, "ObservacionDevolucion" character varying, "FechaResolucionDevolucion" timestamp without time zone, "PuedeSolicitarDevolucion" boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r."Id", r."EstadoOperacion", r."EstadoAdministrativo" = 'PAGADO', r."FechaPago", r."ReferenciaPago",
           CASE WHEN u."Id" IS NOT NULL THEN (u."Nombres" || ' ' || u."Apellidos")::TEXT END,
           r."RolPago",
           r."EstadoDevolucion", r."MotivoDevolucion", r."FechaSolicitudDevolucion",
           r."ObservacionDevolucion", r."FechaResolucionDevolucion",
           fn_puedesolicitardevolucion(r."Id")
    FROM   "Reserva" r
    LEFT JOIN "Usuario" u ON u."Id" = r."PagoRegistradoPor"
    WHERE  r."Id" = _IdReserva
      AND  r."Estado" = 'ACTIVO'
      AND  (_IdCliente IS NULL OR r."IdCliente" = _IdCliente);
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_reporteservicios(_id integer DEFAULT NULL::integer, _idcliente integer DEFAULT NULL::integer, _fechadesde date DEFAULT NULL::date, _fechahasta date DEFAULT NULL::date, _estadooperacion character varying DEFAULT NULL::character varying, _estadoadministrativo character varying DEFAULT NULL::character varying, _codigo character varying DEFAULT NULL::character varying, _empresa character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer, _estadodevolucion character varying DEFAULT NULL::character varying) RETURNS TABLE("Id" integer, "Cliente" text, "Costo" numeric, "Origen" text, "Destino" text, "DistanciaKm" numeric, "Fecha" text, "Hora" text, "TiempoMin" integer, "Bloques" integer, "CapacidadRequerida" integer, "Operador" text, "CodigoUnidad" text, "Estado" text, "EstadoAdministrativo" text, "FechaCompleta" text, "UnidadDetalle" text, "MotivoCancelacion" text, "CanceladoPor" text, "FechaCorta" text, "FechaPago" text, "ReferenciaPago" text, "PagoRegistradoPor" text, "RolPago" text, "EstadoDevolucion" text, "MotivoDevolucion" text, "FechaSolicitudDevolucion" text, "ObservacionDevolucion" text, "FechaResolucionDevolucion" text)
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
             WHEN 'ENCURSO'    THEN 'En curso'
             ELSE INITCAP(LOWER(r."EstadoOperacion"))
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
        r."RolPago"::TEXT,
        r."EstadoDevolucion"::TEXT,
        r."MotivoDevolucion"::TEXT,
        TO_CHAR(r."FechaSolicitudDevolucion", 'DD/MM/YYYY HH24:MI')::TEXT,
        r."ObservacionDevolucion"::TEXT,
        TO_CHAR(r."FechaResolucionDevolucion", 'DD/MM/YYYY HH24:MI')::TEXT
    FROM   "Reserva"  r
    JOIN   "Cliente"  c   ON c."Id"      = r."IdCliente"
    LEFT JOIN "Unidad"     g   ON g."Id"   = r."IdUnidad"
    LEFT JOIN "Operador" o   ON o."Id"   = r."IdOperador"
    LEFT JOIN "Usuario"  u_o ON u_o."Id" = o."IdUsuario"
    LEFT JOIN "Usuario"  u_a ON u_a."Id" = r."ActualizadoPor"
    LEFT JOIN "Usuario"  u_p ON u_p."Id" = r."PagoRegistradoPor"
    WHERE
      r."Estado" = 'ACTIVO'
      -- finalizados, cancelados y los que tienen una devolución (aunque no se hayan ejecutado)
      AND (r."EstadoOperacion" IN ('FINALIZADO', 'CANCELADO') OR r."EstadoDevolucion" IS NOT NULL)
      AND  (_EstadoDevolucion     IS NULL OR _EstadoDevolucion      = ''
            OR r."EstadoDevolucion"     = UPPER(_EstadoDevolucion))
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

CREATE OR REPLACE PROCEDURE public.sp_solicitardevolucion(IN _idreserva integer, IN _idcliente integer, IN _motivo character varying, IN _usuarioid integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    IF NOT EXISTS (SELECT 1 FROM "Reserva" WHERE "Id" = _IdReserva AND "Estado" = 'ACTIVO'
                   AND (_IdCliente IS NULL OR "IdCliente" = _IdCliente)) THEN
        _Mensaje := 'El servicio no existe.';
        RETURN;
    END IF;

    IF COALESCE(TRIM(_Motivo), '') = '' THEN
        _Mensaje := 'Indique el motivo de la devolución.';
        RETURN;
    END IF;

    IF NOT fn_puedesolicitardevolucion(_IdReserva) THEN
        _Mensaje := 'Este servicio no admite una solicitud de devolución: debe estar pagado y haber sido cancelado, '
                 || 'o su fecha debe haber pasado sin que se completara. Si ya la solicitó, está en revisión.';
        RETURN;
    END IF;

    UPDATE "Reserva"
    SET    "EstadoDevolucion"          = 'SOLICITADA',
           "MotivoDevolucion"          = TRIM(_Motivo),
           "FechaSolicitudDevolucion"  = NOW(),
           "ObservacionDevolucion"     = NULL,
           "FechaResolucionDevolucion" = NULL,
           "DevolucionResueltaPor"     = NULL,
           "FechaActualizacion"        = NOW(),
           "ActualizadoPor"            = _UsuarioId
    WHERE  "Id" = _IdReserva;

    _Exitoso := 1;
    _Mensaje := 'Solicitud de devolución enviada. La empresa la revisará.';
END;
$$;

CREATE OR REPLACE PROCEDURE public.sp_resolverdevolucion(IN _idreserva integer, IN _aprobar boolean, IN _observacion character varying, IN _usuarioid integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    IF NOT EXISTS (SELECT 1 FROM "Reserva" WHERE "Id" = _IdReserva AND "Estado" = 'ACTIVO'
                   AND "EstadoDevolucion" = 'SOLICITADA') THEN
        _Mensaje := 'El servicio no tiene una solicitud de devolución pendiente.';
        RETURN;
    END IF;

    IF NOT _Aprobar AND COALESCE(TRIM(_Observacion), '') = '' THEN
        _Mensaje := 'Indique el motivo del rechazo para informar al cliente.';
        RETURN;
    END IF;

    IF _Aprobar THEN
        UPDATE "Reserva"
        SET    "EstadoDevolucion"          = 'APROBADA',
               "EstadoAdministrativo"      = 'PENDIENTE',
               "EstadoOperacion"           = 'CANCELADO',
               "MotivoCancelacion"         = COALESCE("MotivoCancelacion", 'Devolución aprobada: ' || "MotivoDevolucion"),
               "IdUnidad"                  = CASE WHEN "EstadoOperacion" = 'CANCELADO' THEN "IdUnidad" ELSE NULL END,
               "IdOperador"                = CASE WHEN "EstadoOperacion" = 'CANCELADO' THEN "IdOperador" ELSE NULL END,
               "ObservacionDevolucion"     = NULLIF(TRIM(_Observacion), ''),
               "FechaResolucionDevolucion" = NOW(),
               "DevolucionResueltaPor"     = _UsuarioId,
               "FechaActualizacion"        = NOW(),
               "ActualizadoPor"            = _UsuarioId
        WHERE  "Id" = _IdReserva;
        _Mensaje := 'Devolución aprobada. El servicio quedó cancelado y el pago como devuelto.';
    ELSE
        UPDATE "Reserva"
        SET    "EstadoDevolucion"          = 'RECHAZADA',
               "ObservacionDevolucion"     = TRIM(_Observacion),
               "FechaResolucionDevolucion" = NOW(),
               "DevolucionResueltaPor"     = _UsuarioId,
               "FechaActualizacion"        = NOW(),
               "ActualizadoPor"            = _UsuarioId
        WHERE  "Id" = _IdReserva;
        _Mensaje := 'Devolución rechazada. Se informará el motivo al cliente.';
    END IF;

    _Exitoso := 1;
END;
$$;

COMMIT;
