-- =====================================================================
-- FLOTIQ — Migración 006: pagos anticipados visibles en Cobranzas
--   fn_reporteservicios lista también los servicios pagados que aún no se
--   finalizan (reservados, asignados o en curso). Requiere la 005.
--   psql -U postgres -d flotiq -v ON_ERROR_STOP=1 -f migraciones/006_cobranzas_pagos_anticipados.sql
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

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
      -- finalizados, cancelados, pagados por adelantado y los que tienen una devolución
      AND (r."EstadoOperacion" IN ('FINALIZADO', 'CANCELADO')
           OR r."EstadoAdministrativo" = 'PAGADO'
           OR r."EstadoDevolucion" IS NOT NULL)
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

COMMIT;
