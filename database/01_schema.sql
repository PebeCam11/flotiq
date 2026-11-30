-- =====================================================================
-- FLOTIQ — Esquema de base de datos (PostgreSQL 17+)
-- Plataforma de planificación y despacho de flotas.
-- Derivado del esquema de ROMO (reserva de grúas) y generalizado para
-- cualquier tipo de flota: grúas, camiones mineros, limusinas, carga…
--
-- Orden de ejecución:
--   01_schema.sql  → tablas, funciones (fn_) y procedimientos (sp_)
--   02_seed_base.sql → datos mínimos (admin, parámetros, horarios)
--   presets/*.sql  → personalización por vertical (opcional, uno solo)
-- =====================================================================
--



SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: tipo_item_servicio; Type: TYPE; Schema: public
--

CREATE TYPE public.tipo_item_servicio AS (
	"Tipo" character varying(100),
	"Identificador" character varying(30),
	"Descripcion" character varying(200),
	"Observacion" character varying(100)
);


--
-- Name: fn_disponibilidadunidades(date, smallint); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_disponibilidadunidades(_fechaservicio date, _capacidad smallint DEFAULT NULL::smallint, _idtipounidad integer DEFAULT NULL::integer) RETURNS TABLE("Hora" time without time zone, "Capacidad" smallint, "CantidadReservas" integer, "CantidadUnidades" integer, "CantidadUnidadesDisponible" integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    WITH
    "Bloques" AS (
        SELECT make_time(n, 0, 0) AS "Bloque"
        FROM   generate_series(8, 23) AS s(n)
    ),
    "Capacidades" AS (
        SELECT DISTINCT g."Capacidad"
        FROM   "Unidad" g
        WHERE  g."Estado"          = 'ACTIVO'
          AND  g."EstadoOperacion" = 'OPERATIVA'
          AND  (_Capacidad IS NULL OR g."Capacidad" = _Capacidad)
          AND  (_IdTipoUnidad IS NULL OR g."IdTipoUnidad" = _IdTipoUnidad)
    ),
    "UnidadesPorCapacidad" AS (
        SELECT
            c."Capacidad",
            (
                SELECT COUNT(*)::INT
                FROM   "Unidad" g
                WHERE  g."Estado"          = 'ACTIVO'
                  AND  g."EstadoOperacion" = 'OPERATIVA'
                  AND  g."Capacidad"       >= c."Capacidad"
                  AND  (_IdTipoUnidad IS NULL OR g."IdTipoUnidad" = _IdTipoUnidad)
            ) AS "TotalUnidades"
        FROM "Capacidades" c
    ),
    "ReservasActivas" AS (
        SELECT r."HoraInicio", r."HoraFin", r."CapacidadRequerida"
        FROM   "Reserva" r
        WHERE  r."FechaServicio"   = _FechaServicio
          AND  r."Estado"          = 'ACTIVO'
          AND  r."EstadoOperacion" != 'CANCELADO'
          AND  (_Capacidad IS NULL OR r."CapacidadRequerida" = _Capacidad)
          AND  (_IdTipoUnidad IS NULL OR r."IdTipoUnidad" = _IdTipoUnidad)
        UNION ALL
        SELECT t."HoraInicio", t."HoraFin", t."CapacidadRequerida"
        FROM   "TimerReserva" t
        WHERE  t."FechaServicio"   = _FechaServicio
          AND  t."Estado"          = 'ACTIVO'
          AND  t."EstadoOperacion" != 'CANCELADO'
          AND  (_Capacidad IS NULL OR t."CapacidadRequerida" = _Capacidad)
          AND  (_IdTipoUnidad IS NULL OR t."IdTipoUnidad" = _IdTipoUnidad)
    ),
    "Base" AS (
        SELECT b."Bloque", c."Capacidad"
        FROM   "Bloques"     b
        CROSS JOIN "Capacidades" c
    ),
    "Ocupacion" AS (
        SELECT
            bs."Bloque",
            bs."Capacidad",
            COUNT(r."CapacidadRequerida")::INT AS "CantidadReservas"
        FROM "Base" bs
        LEFT JOIN "ReservasActivas" r
               ON r."CapacidadRequerida" = bs."Capacidad"
              AND (
                    CASE
                        WHEN r."HoraFin" > r."HoraInicio"
                            THEN bs."Bloque" >= r."HoraInicio"
                             AND bs."Bloque" <  r."HoraFin"
                        ELSE bs."Bloque" >= r."HoraInicio"
                          OR bs."Bloque" <  r."HoraFin"
                    END
                  )
        GROUP BY bs."Bloque", bs."Capacidad"
    )
    SELECT
        o."Bloque"                                              AS "Hora",
        o."Capacidad",
        o."CantidadReservas",
        g."TotalUnidades"                                         AS "CantidadUnidades",
        GREATEST(g."TotalUnidades" - o."CantidadReservas", 0)    AS "CantidadUnidadesDisponible"
    FROM "Ocupacion"         o
    JOIN "UnidadesPorCapacidad" g ON g."Capacidad" = o."Capacidad"
    ORDER BY o."Bloque", o."Capacidad";
END;
$$;


--
-- Name: fn_listbitamant(integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listbitamant(_idunidad integer) RETURNS TABLE("Titulo" text, "FechaCreacion" text, "Responsable" character varying, "Kilometraje" integer, "Nota" text, "EstadoOperacion" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        CASE b."EstadoOperacion"
            WHEN 'OPERATIVA' THEN 'Retorno a Operativa'::TEXT
            WHEN 'ENTALLER'  THEN 'Ingreso a Mantenimiento'::TEXT
            ELSE                   b."EstadoOperacion"::TEXT
        END,
        TO_CHAR(b."FechaCreacion", 'YYYY-MM-DD'),
        b."NombreResponsable",
        b."Kilometraje",
        b."Nota",
        b."EstadoOperacion"
    FROM  "BitacoraMantenimiento" b
    WHERE b."IdUnidad" = _IdUnidad
      AND b."Estado" = 'ACTIVO'
    ORDER BY b."FechaCreacion" DESC;
END;
$$;


--
-- Name: fn_listcapacidadesunidades(_idtipounidad integer DEFAULT NULL::integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listcapacidadesunidades(_idtipounidad integer DEFAULT NULL::integer) RETURNS TABLE("Capacidad" smallint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT g."Capacidad"
    FROM   "Unidad" g
    WHERE  g."Estado"          = 'ACTIVO'
      AND  g."EstadoOperacion" = 'OPERATIVA'
      AND  (_IdTipoUnidad IS NULL OR g."IdTipoUnidad" = _IdTipoUnidad)
    ORDER BY 1;
END;
$$;




--
-- Name: fn_listclientes(character varying, integer, character varying, character varying, integer, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listclientes(_estado character varying DEFAULT NULL::character varying, _id integer DEFAULT NULL::integer, _empresa character varying DEFAULT NULL::character varying, _contacto character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer) RETURNS TABLE("Id" integer, "Empresa" character varying, "NomContacto" character varying, "NroContacto" character varying, "CorreoContacto" character varying, "TarifaBase" numeric, "TarifaKm" numeric, "TipoTarifaBase" character varying, "TipoTarifaKm" character varying, "Estado" character varying, "Alias" character varying, "Contrasena" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT nte."Id",
           nte."Empresa",
           nte."NomContacto",
           nte."NroContacto",
           nte."CorreoContacto",
           nte."TarifaBase",
           nte."TarifaKm",
           CASE WHEN nte."TarifaBase" = 0 THEN 'GLOBAL' ELSE 'CUSTOM' END::VARCHAR(10),
           CASE WHEN nte."TarifaKm"   = 0 THEN 'GLOBAL' ELSE 'CUSTOM' END::VARCHAR(10),
           nte."Estado",
           rio."Alias",
           rio."Contrasena"
    FROM   "Cliente" nte
    INNER JOIN "Usuario" rio ON nte."IdUsuario" = rio."Id"
    WHERE  (_Estado   IS NULL OR nte."Estado"      =     _Estado)
      AND  (_Id       IS NULL OR nte."Id"           =     _Id)
      AND  (_Empresa  IS NULL OR nte."Empresa"      ILIKE '%' || _Empresa  || '%')
      AND  (_Contacto IS NULL OR nte."NomContacto"  ILIKE '%' || _Contacto || '%')
    ORDER BY nte."Id" ASC
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;


--
-- Name: fn_listconfiguracionhorario(character varying, character varying); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listconfiguracionhorario(_rol character varying, _estado character varying) RETURNS TABLE("Id" integer, "NroDia" smallint, "NombreDia" character varying, "Estado" character varying, "HoraInicio" time without time zone, "HoraFinal" time without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        ch."Id"::INT,
        ch."NroDia",
        ch."NombreDia",
        ch."Estado",
        ch."HoraInicio",
        ch."HoraFinal"
    FROM   "ConfiguracionHorario" ch
    WHERE  (_Rol    IS NULL OR ch."Rol"    = _Rol)
      AND  (_Estado IS NULL OR ch."Estado" = _Estado)
    ORDER  BY CASE WHEN ch."NroDia" = 1 THEN 8 ELSE ch."NroDia" END;
END;
$$;


--
-- Name: fn_listdispoperador(integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listdispoperador(_idoperador integer) RETURNS TABLE("Id" integer, "NroDia" smallint, "NombreDia" character varying, "HoraInicio" time without time zone, "HoraFin" time without time zone, "TotalHorasSemanales" integer, "DiasActivos" integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    WITH resumen AS (
        SELECT
            COALESCE(
                SUM(EXTRACT(EPOCH FROM (d2."HoraFin" - d2."HoraInicio")) / 3600)::INT,
                0
            )                              AS total_horas,
            COUNT(DISTINCT d2."NroDia")::INT AS dias_activos
        FROM "Disponibilidad" d2
        WHERE d2."IdOperador" = _IdOperador
          AND d2."Estado"     = 'ACTIVO'
    )
    SELECT
        d."Id"::INT,
        d."NroDia",
        d."NombreDia",
        d."HoraInicio",
        d."HoraFin",
        r.total_horas::INT,
        r.dias_activos::INT
    FROM   "Disponibilidad" d
    CROSS  JOIN resumen r
    WHERE  d."IdOperador" = _IdOperador
      AND  d."Estado"     = 'ACTIVO'
    ORDER  BY d."NroDia", d."HoraInicio";
END;
$$;


--
-- Name: fn_listexcepciones(character varying, integer, character varying, date, date, integer, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listexcepciones(_estado character varying, _id integer, _motivo character varying, _fechainicio date, _fechafin date, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer) RETURNS TABLE("Id" integer, "FechaFormatCorta" character varying, "FechaFormatLarga" character varying, "Motivo" character varying, "Alcance" character varying, "TiempoInicio" character varying, "TiempoFinal" character varying, "DescripcionMotivo" character varying, "Estado" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        e."Id"::INT,
        TO_CHAR(e."Fecha", 'YYYY-MM-DD')::VARCHAR(10),
        (
        CASE EXTRACT(DOW FROM e."Fecha")
            WHEN 0 THEN 'Domingo'
            WHEN 1 THEN 'Lunes'
            WHEN 2 THEN 'Martes'
            WHEN 3 THEN 'Miércoles'
            WHEN 4 THEN 'Jueves'
            WHEN 5 THEN 'Viernes'
            WHEN 6 THEN 'Sábado'
        END
        || ', ' ||
        EXTRACT(DAY FROM e."Fecha") || ' de ' ||
        CASE EXTRACT(MONTH FROM e."Fecha")
            WHEN 1 THEN 'Enero'
            WHEN 2 THEN 'Febrero'
            WHEN 3 THEN 'Marzo'
            WHEN 4 THEN 'Abril'
            WHEN 5 THEN 'Mayo'
            WHEN 6 THEN 'Junio'
            WHEN 7 THEN 'Julio'
            WHEN 8 THEN 'Agosto'
            WHEN 9 THEN 'Septiembre'
            WHEN 10 THEN 'Octubre'
            WHEN 11 THEN 'Noviembre'
            WHEN 12 THEN 'Diciembre'
        END
        || ' de ' ||
        EXTRACT(YEAR FROM e."Fecha")
        )::VARCHAR(50),
        e."Motivo",
        CASE
            WHEN e."TiempoInicio" = '00:00:00' AND e."TiempoFinal" = '23:59:00'
            THEN 'Día Completo'::VARCHAR(15)
            ELSE 'Rango de Horas'::VARCHAR(15)
        END AS "Alcance",
        TO_CHAR(e."TiempoInicio", 'HH24:MI')::VARCHAR(5),
        TO_CHAR(e."TiempoFinal",  'HH24:MI')::VARCHAR(5),
        e."DescripcionMotivo",
        e."Estado"
    FROM   "Excepcion" e
    WHERE  (_Estado              IS NULL OR e."Estado"  = _Estado)
      AND  (_Id                  IS NULL OR e."Id"      = _Id)
      AND  (_Motivo              IS NULL OR e."Motivo" ILIKE '%' || _Motivo || '%')
      AND  (_FechaInicio IS NULL OR e."Fecha" >= _FechaInicio)
      AND  (_FechaFin    IS NULL OR e."Fecha" <= _FechaFin)
    ORDER  BY e."Fecha" DESC, e."TiempoInicio"
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;


--
-- Name: fn_listunidades(character varying, character varying, integer, character varying, character varying, character varying, integer, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listunidades(_estado character varying DEFAULT NULL::character varying, _estadooperacion character varying DEFAULT NULL::character varying, _id integer DEFAULT NULL::integer, _codigo character varying DEFAULT NULL::character varying, _marca character varying DEFAULT NULL::character varying, _modelo character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer, _idtipounidad integer DEFAULT NULL::integer) RETURNS TABLE("Id" integer, "Codigo" character varying, "Marca" character varying, "Modelo" character varying, "AnioFabricacion" smallint, "Capacidad" smallint, "FecVenDocumento" text, "FecVenDocumentoRaw" date, "EstadoOperacion" character varying, "Estado" character varying, "IdTipoUnidad" integer, "TipoUnidad" character varying, "UnidadCapacidad" character varying, "Atributos" jsonb)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        rua."Id",
        rua."Codigo",
        rua."Marca",
        rua."Modelo",
        rua."AnioFabricacion",
        rua."Capacidad",
        TO_CHAR(rua."FecVenDocumento", 'DD/MM/YYYY'),
        rua."FecVenDocumento",
        rua."EstadoOperacion",
        rua."Estado",
        rua."IdTipoUnidad",
        tu."Nombre",
        tu."UnidadCapacidad",
        rua."Atributos"
    FROM "Unidad" AS rua
    INNER JOIN "TipoUnidad" tu ON tu."Id" = rua."IdTipoUnidad"
    WHERE (_EstadoOperacion IS NULL OR rua."EstadoOperacion" = _EstadoOperacion)
      AND (_Estado          IS NULL OR rua."Estado"          = _Estado)
      AND (_Id              IS NULL OR rua."Id"              = _Id)
      AND (_Codigo           IS NULL OR rua."Codigo"  ILIKE '%' || _Codigo  || '%')
      AND (_Marca           IS NULL OR rua."Marca"  ILIKE '%' || _Marca  || '%')
      AND (_Modelo          IS NULL OR rua."Modelo" ILIKE '%' || _Modelo || '%')
      AND (_IdTipoUnidad    IS NULL OR rua."IdTipoUnidad" = _IdTipoUnidad)
    ORDER BY rua."Id"
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;


--
-- Name: fn_listhorariosdisponibles(date, character varying, smallint); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listhorariosdisponibles(_fechaseleccionada date, _rol character varying, _capacidad smallint, _idtipounidad integer) RETURNS TABLE("Hora" time without time zone, "Estado" character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_NroDia         SMALLINT;
    v_HoraInicio     TIME;
    v_HoraFinal      TIME;
    v_MaxOffset      INT;
    v_FechaInicioDT  TIMESTAMP;
    v_TiempoCorte    INT;
    v_UnidadesCapacidad INT;
BEGIN

    v_NroDia := (EXTRACT(DOW FROM _FechaSeleccionada)::INT + 1)::SMALLINT;

    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" po WHERE po."Estado" = 'ACTIVO';

    SELECT ch."HoraInicio",ch."HoraFinal"
    INTO   v_HoraInicio,v_HoraFinal
    FROM   "ConfiguracionHorario" ch
    WHERE  ch."NroDia" = v_NroDia AND ch."Estado" = 'ACTIVO' AND ch."Rol" = _Rol;

    IF v_HoraInicio IS NULL THEN RETURN; END IF;

    v_FechaInicioDT := _FechaSeleccionada + v_HoraInicio;
    v_MaxOffset     := CASE WHEN v_HoraFinal <= v_HoraInicio
                            THEN EXTRACT(EPOCH FROM (v_HoraFinal - v_HoraInicio))::INT / 3600 + 24
                            ELSE EXTRACT(EPOCH FROM (v_HoraFinal - v_HoraInicio))::INT / 3600
                       END;

    SELECT COUNT(*)::INT INTO v_UnidadesCapacidad
    FROM   "Unidad"
    WHERE  "Unidad"."Estado" = 'ACTIVO' AND "Unidad"."EstadoOperacion" = 'OPERATIVA' AND "Unidad"."IdTipoUnidad" = _IdTipoUnidad AND "Unidad"."Capacidad" >= _Capacidad;

    RETURN QUERY
    WITH
    "HorasGeneradas" AS (
        SELECT s.n AS "OffsetHoras" FROM generate_series(0, v_MaxOffset) AS s(n)
    ),
    "SupplyPorNivel" AS (
        SELECT g."Capacidad" AS "Lvl", COUNT(*)::INT AS "Supply"
        FROM   "Unidad" g WHERE g."Estado" = 'ACTIVO' AND g."EstadoOperacion" = 'OPERATIVA' AND g."IdTipoUnidad" = _IdTipoUnidad
        GROUP BY g."Capacidad"
    ),
    "SlotDemanda" AS (
        SELECT h."OffsetHoras",
               v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL AS "SlotDT",
               s."Lvl", s."Supply",
               COALESCE(r."Cnt",0) + COALESCE(t."Cnt",0) AS "Demand"
        FROM "HorasGeneradas" h CROSS JOIN "SupplyPorNivel" s
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "Reserva" r2
            WHERE  r2."FechaServicio"   = _FechaSeleccionada
              AND  r2."EstadoOperacion" <> 'CANCELADO'
              AND  r2."CapacidadRequerida"   = s."Lvl"
              AND  r2."IdTipoUnidad" = _IdTipoUnidad
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       >= r2."FechaServicio" + r2."HoraInicio"
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       <  CASE WHEN r2."HoraFin" <= r2."HoraInicio"
                                THEN r2."FechaServicio" + r2."HoraFin" + INTERVAL '1 day'
                                ELSE r2."FechaServicio" + r2."HoraFin" END
        ) r ON TRUE
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "TimerReserva" tr2
            WHERE  tr2."FechaServicio" = _FechaSeleccionada
              AND  tr2."CapacidadRequerida" = s."Lvl"
              AND  tr2."IdTipoUnidad" = _IdTipoUnidad
              AND  tr2."FechaCreacion" + (tr2."TimerExpiracion" || ' minutes')::INTERVAL > NOW()
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       >= tr2."FechaServicio" + tr2."HoraInicio"
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       <  CASE WHEN tr2."HoraFin" <= tr2."HoraInicio"
                                THEN tr2."FechaServicio" + tr2."HoraFin" + INTERVAL '1 day'
                                ELSE tr2."FechaServicio" + tr2."HoraFin" END
        ) t ON TRUE
    ),
    "Sufijos" AS (
        SELECT "OffsetHoras",
            SUM("Demand") OVER (PARTITION BY "OffsetHoras" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufD",
            SUM("Supply") OVER (PARTITION BY "OffsetHoras" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufG"
        FROM "SlotDemanda" WHERE "Lvl" < _Capacidad
    ),
    "Overflow" AS (
        SELECT "OffsetHoras", GREATEST(0,MAX("SufD"-"SufG")) AS "Overflow"
        FROM   "Sufijos" GROUP BY "OffsetHoras"
    ),
    "DemandaDirecta" AS (
        SELECT "OffsetHoras", SUM("Demand") AS "DemandaK"
        FROM   "SlotDemanda" WHERE "Lvl" >= _Capacidad GROUP BY "OffsetHoras"
    ),
    "SlotConsolidado" AS (
        SELECT h."OffsetHoras",
               v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL AS "SlotDT",
               COALESCE(dd."DemandaK",0) + COALESCE(ov."Overflow",0) AS "OcupacionEfectiva"
        FROM "HorasGeneradas" h
        LEFT JOIN "DemandaDirecta" dd ON dd."OffsetHoras" = h."OffsetHoras"
        LEFT JOIN "Overflow"       ov ON ov."OffsetHoras" = h."OffsetHoras"
    )
    SELECT sc."SlotDT"::TIME,
           CASE WHEN EXISTS (
               SELECT 1 FROM "Excepcion" e
               WHERE  e."Fecha" = _FechaSeleccionada AND e."Estado" = 'ACTIVO'
                 AND  sc."SlotDT" >= _FechaSeleccionada + e."TiempoInicio"
                 AND  sc."SlotDT" <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                          THEN _FechaSeleccionada + e."TiempoFinal" + INTERVAL '1 day'
                                          ELSE _FechaSeleccionada + e."TiempoFinal" END
           ) THEN 'EXCEPCION' ELSE 'DISPONIBLE' END::VARCHAR(10)
    FROM "SlotConsolidado" sc
    WHERE
        (_Rol = 'ADMINISTRADOR' OR NOT EXISTS (
            SELECT 1 FROM "Excepcion" e
            WHERE  e."Fecha" = _FechaSeleccionada AND e."Estado" = 'ACTIVO'
              AND  sc."SlotDT" >= _FechaSeleccionada + e."TiempoInicio"
              AND  sc."SlotDT" <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                       THEN _FechaSeleccionada + e."TiempoFinal" + INTERVAL '1 day'
                                       ELSE _FechaSeleccionada + e."TiempoFinal" END
        ))
        AND (_FechaSeleccionada > CURRENT_DATE
             OR sc."SlotDT" - (v_TiempoCorte || ' hours')::INTERVAL > NOW())
        AND sc."OcupacionEfectiva" < v_UnidadesCapacidad
    ORDER BY sc."SlotDT";
END;
$$;


--
-- Name: fn_listhorariosreprogramacion(date, character varying, smallint, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listhorariosreprogramacion(_fechaseleccionada date, _rol character varying, _capacidad smallint, _idreserva integer) RETURNS TABLE("Hora" time without time zone, "Estado" character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_NroDia         SMALLINT;
    v_HoraInicio     TIME;
    v_HoraFinal      TIME;
    v_MaxOffset      INT;
    v_FechaInicioDT  TIMESTAMP;
    v_TiempoCorte    INT;
    v_UnidadesCapacidad INT;
    v_IdTipoUnidad   INT;
BEGIN

    SELECT r."IdTipoUnidad" INTO v_IdTipoUnidad FROM "Reserva" r WHERE r."Id" = _IdReserva;

    v_NroDia := (EXTRACT(DOW FROM _FechaSeleccionada)::INT + 1)::SMALLINT;

    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" po WHERE po."Estado" = 'ACTIVO';

    SELECT ch."HoraInicio",ch."HoraFinal"
    INTO   v_HoraInicio,v_HoraFinal
    FROM   "ConfiguracionHorario" ch
    WHERE  ch."NroDia" = v_NroDia AND ch."Estado" = 'ACTIVO' AND ch."Rol" = _Rol;

    IF v_HoraInicio IS NULL THEN RETURN; END IF;

    v_FechaInicioDT := _FechaSeleccionada + v_HoraInicio;
    v_MaxOffset     := CASE WHEN v_HoraFinal <= v_HoraInicio
                            THEN EXTRACT(EPOCH FROM (v_HoraFinal - v_HoraInicio))::INT / 3600 + 24
                            ELSE EXTRACT(EPOCH FROM (v_HoraFinal - v_HoraInicio))::INT / 3600
                       END;

    SELECT COUNT(*)::INT INTO v_UnidadesCapacidad
    FROM   "Unidad"
    WHERE  "Unidad"."Estado" = 'ACTIVO' AND "Unidad"."EstadoOperacion" = 'OPERATIVA' AND "Unidad"."IdTipoUnidad" = v_IdTipoUnidad AND "Unidad"."Capacidad" >= _Capacidad;

    RETURN QUERY
    WITH
    "HorasGeneradas" AS (
        SELECT s.n AS "OffsetHoras" FROM generate_series(0, v_MaxOffset) AS s(n)
    ),
    "SupplyPorNivel" AS (
        SELECT g."Capacidad" AS "Lvl", COUNT(*)::INT AS "Supply"
        FROM   "Unidad" g WHERE g."Estado" = 'ACTIVO' AND g."EstadoOperacion" = 'OPERATIVA' AND g."IdTipoUnidad" = v_IdTipoUnidad
        GROUP BY g."Capacidad"
    ),
    "SlotDemanda" AS (
        SELECT h."OffsetHoras",
               v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL AS "SlotDT",
               s."Lvl", s."Supply",
               COALESCE(r."Cnt",0) + COALESCE(t."Cnt",0) AS "Demand"
        FROM "HorasGeneradas" h CROSS JOIN "SupplyPorNivel" s
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "Reserva" r2
            WHERE  r2."FechaServicio"   = _FechaSeleccionada
              AND  r2."EstadoOperacion" <> 'CANCELADO'
              AND  r2."Id"             <> _IdReserva
              AND  r2."CapacidadRequerida"   = s."Lvl"
              AND  r2."IdTipoUnidad" = v_IdTipoUnidad
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       >= r2."FechaServicio" + r2."HoraInicio"
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       <  CASE WHEN r2."HoraFin" <= r2."HoraInicio"
                                THEN r2."FechaServicio" + r2."HoraFin" + INTERVAL '1 day'
                                ELSE r2."FechaServicio" + r2."HoraFin" END
        ) r ON TRUE
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "TimerReserva" tr2
            WHERE  tr2."FechaServicio" = _FechaSeleccionada
              AND  tr2."CapacidadRequerida" = s."Lvl"
              AND  tr2."IdTipoUnidad" = v_IdTipoUnidad
              AND  tr2."FechaCreacion" + (tr2."TimerExpiracion" || ' minutes')::INTERVAL > NOW()
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       >= tr2."FechaServicio" + tr2."HoraInicio"
              AND  (v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL)
                       <  CASE WHEN tr2."HoraFin" <= tr2."HoraInicio"
                                THEN tr2."FechaServicio" + tr2."HoraFin" + INTERVAL '1 day'
                                ELSE tr2."FechaServicio" + tr2."HoraFin" END
        ) t ON TRUE
    ),
    "Sufijos" AS (
        SELECT "OffsetHoras",
            SUM("Demand") OVER (PARTITION BY "OffsetHoras" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufD",
            SUM("Supply") OVER (PARTITION BY "OffsetHoras" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufG"
        FROM "SlotDemanda" WHERE "Lvl" < _Capacidad
    ),
    "Overflow" AS (
        SELECT "OffsetHoras", GREATEST(0,MAX("SufD"-"SufG")) AS "Overflow"
        FROM   "Sufijos" GROUP BY "OffsetHoras"
    ),
    "DemandaDirecta" AS (
        SELECT "OffsetHoras", SUM("Demand") AS "DemandaK"
        FROM   "SlotDemanda" WHERE "Lvl" >= _Capacidad GROUP BY "OffsetHoras"
    ),
    "SlotConsolidado" AS (
        SELECT h."OffsetHoras",
               v_FechaInicioDT + (h."OffsetHoras" || ' hours')::INTERVAL AS "SlotDT",
               COALESCE(dd."DemandaK",0) + COALESCE(ov."Overflow",0) AS "OcupacionEfectiva"
        FROM "HorasGeneradas" h
        LEFT JOIN "DemandaDirecta" dd ON dd."OffsetHoras" = h."OffsetHoras"
        LEFT JOIN "Overflow"       ov ON ov."OffsetHoras" = h."OffsetHoras"
    )
    SELECT sc."SlotDT"::TIME,
           CASE WHEN EXISTS (
               SELECT 1 FROM "Excepcion" e
               WHERE  e."Fecha" = _FechaSeleccionada AND e."Estado" = 'ACTIVO'
                 AND  sc."SlotDT" >= _FechaSeleccionada + e."TiempoInicio"
                 AND  sc."SlotDT" <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                          THEN _FechaSeleccionada + e."TiempoFinal" + INTERVAL '1 day'
                                          ELSE _FechaSeleccionada + e."TiempoFinal" END
           ) THEN 'EXCEPCION' ELSE 'DISPONIBLE' END::VARCHAR(10)
    FROM "SlotConsolidado" sc
    WHERE
        (_Rol = 'ADMINISTRADOR' OR NOT EXISTS (
            SELECT 1 FROM "Excepcion" e
            WHERE  e."Fecha" = _FechaSeleccionada AND e."Estado" = 'ACTIVO'
              AND  sc."SlotDT" >= _FechaSeleccionada + e."TiempoInicio"
              AND  sc."SlotDT" <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                       THEN _FechaSeleccionada + e."TiempoFinal" + INTERVAL '1 day'
                                       ELSE _FechaSeleccionada + e."TiempoFinal" END
        ))
        AND (_FechaSeleccionada > CURRENT_DATE
             OR sc."SlotDT" - (v_TiempoCorte || ' hours')::INTERVAL > NOW())
        AND sc."OcupacionEfectiva" < v_UnidadesCapacidad
    ORDER BY sc."SlotDT";
END;
$$;


--
-- Name: fn_listoperadores(character varying, integer, character varying, character varying, integer, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listoperadores(_estado character varying DEFAULT NULL::character varying, _id integer DEFAULT NULL::integer, _nombrecompleto character varying DEFAULT NULL::character varying, _nrolicencia character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer) RETURNS TABLE("Id" integer, "Alias" character varying, "NombresCompleto" text, "Nombres" character varying, "Apellidos" character varying, "Correo" character varying, "Telefono" character varying, "NroLicencia" character varying, "FecVenLic" date, "Estado" character varying, "ProximaFechaServicio" date, "ProximaHoraServicio" time without time zone, "TotalServiciosAsignados" integer, "TotalHorasSemanales" integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        o."Id",
        u."Alias",
        (u."Nombres" || ' ' || u."Apellidos")::TEXT AS "NombresCompleto",
        u."Nombres",
        u."Apellidos",
        u."Correo",
        u."Telefono",
        o."NroLicencia",
        o."FecVenLic",
        o."Estado",
        prx."FechaServicio"                 AS "ProximaFechaServicio",
        prx."HoraInicio"                    AS "ProximaHoraServicio",
        COALESCE(cnt."Total",       0)::INT AS "TotalServiciosAsignados",
        COALESCE(disp."TotalHoras", 0)::INT AS "TotalHorasSemanales"
    FROM "Operador" o
    INNER JOIN "Usuario" u ON u."Id" = o."IdUsuario"
    LEFT JOIN LATERAL (
        SELECT r."FechaServicio", r."HoraInicio"
        FROM   "Reserva" r
        WHERE  r."IdOperador"      = o."Id"
          AND  r."Estado"          = 'ACTIVO'
          AND  r."EstadoOperacion" NOT IN ('CANCELADO','FINALIZADO')
          AND  r."FechaServicio"  >= CURRENT_DATE
        ORDER BY r."FechaServicio", r."HoraInicio"
        LIMIT 1
    ) prx ON TRUE
    LEFT JOIN LATERAL (
        SELECT COUNT(*)::INT AS "Total"
        FROM   "Reserva" r2
        WHERE  r2."IdOperador"      = o."Id"
          AND  r2."Estado"          = 'ACTIVO'
          AND  r2."EstadoOperacion" NOT IN ('CANCELADO','FINALIZADO')
          AND  r2."FechaServicio"  >= CURRENT_DATE
    ) cnt ON TRUE
    LEFT JOIN LATERAL (
        SELECT SUM(EXTRACT(EPOCH FROM (d."HoraFin" - d."HoraInicio")) / 3600)::INT AS "TotalHoras"
        FROM   "Disponibilidad" d
        WHERE  d."IdOperador" = o."Id"
          AND  d."Estado"     = 'ACTIVO'
    ) disp ON TRUE
    WHERE (_Estado         IS NULL OR o."Estado"      =     _Estado)
      AND (_Id             IS NULL OR o."Id"          =     _Id)
      AND (_NombreCompleto IS NULL OR (u."Nombres" || ' ' || u."Apellidos") ILIKE '%' || _NombreCompleto || '%')
      AND (_NroLicencia    IS NULL OR o."NroLicencia" ILIKE '%' || _NroLicencia    || '%')
    ORDER BY o."Id"
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;


--
-- Name: fn_listreservas(character varying, integer, date, date, integer, integer, character varying, integer, integer, integer, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listreservas(_estadooperacion character varying, _id integer, _fechainicio date, _fechafin date, _idoperador integer, _idunidad integer, _estadoadministrativo character varying, _idcliente integer, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer, _direccion character varying DEFAULT NULL::character varying, _nombreoperador character varying DEFAULT NULL::character varying, _codigounidad character varying DEFAULT NULL::character varying, _nombrecliente character varying DEFAULT NULL::character varying) RETURNS TABLE("Id" integer, "DireccionOrigen" text, "CoordLatOrigen" character varying, "CoordLonOrigen" character varying, "DireccionDestino" text, "CoordLatDestino" character varying, "CoordLonDestino" character varying, "CapacidadRequerida" smallint, "FechaServicio" character varying, "HoraInicio" character varying, "HoraFin" character varying, "NroBloques" integer, "DistanciaKm" numeric, "TiempoEstimado" integer, "TiempoManiobra" integer, "TiempoRetorno" integer, "Estado" character varying, "EstadoOperacion" character varying, "NombreCliente" text, "UnidadAsignada" text, "OperadorAsignado" text, "Items" json, "FechaHoraFormateada" text, "CantidadItems" integer, "EstadoAdministrativo" character varying, "Costo" numeric, "NombreCompletoOperador" text, "CodigoUnidad" character varying, "CostoKm" numeric, "CostoBase" numeric, "IdTipoUnidad" integer, "TipoUnidad" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r."Id",
           r."DireccionOrigen",
           r."CoordLatOrigen",
           r."CoordLonOrigen",
           r."DireccionDestino",
           r."CoordLatDestino",
           r."CoordLonDestino",
           r."CapacidadRequerida",
           TO_CHAR(r."FechaServicio", 'YYYY-MM-DD')::VARCHAR(10),
           TO_CHAR(r."HoraInicio",    'HH24:MI')::VARCHAR(5),
           TO_CHAR(r."HoraFin",       'HH24:MI')::VARCHAR(5),
           r."NroBloques",
           r."DistanciaKm",r."TiempoEstimado",r."TiempoManiobra",r."TiempoRetorno",
           r."Estado",r."EstadoOperacion",
           (u_c."Nombres" || ' ' || u_c."Apellidos")::TEXT,
           CASE WHEN g."Id" IS NOT NULL
                THEN g."Codigo" || ' - ' || g."Marca" || ' ' || g."Modelo"
                ELSE NULL END::TEXT,
           CASE WHEN o."Id" IS NOT NULL
                THEN u."Nombres" || ' ' || u."Apellidos"
                ELSE NULL END::TEXT,
           COALESCE(
               (SELECT json_agg(
                   json_build_object(
                       'Identificador', v."Identificador",
                       'Descripcion',   v."Descripcion",
                       'Tipo',        v."Tipo",
                       'Observacion', v."Observacion"
                   ) ORDER BY v."Id"
               )
               FROM "ItemServicio" v
               WHERE v."IdReserva" = r."Id" AND v."Estado" = 'ACTIVO'),
               '[]'::json
           ),
           TO_CHAR(r."FechaServicio", 'DD/MM/YYYY') || ' · ' || TO_CHAR(r."HoraInicio", 'HH24:MI'),
           (SELECT COUNT(*)::INT FROM "ItemServicio" v2 WHERE v2."IdReserva" = r."Id" AND v2."Estado" = 'ACTIVO'),
           r."EstadoAdministrativo",
           ((r."CostoKm" * r."DistanciaKm" + r."CostoBase") * fn_factorcobro(r."CapacidadRequerida"))::DECIMAL(10,2),
           CASE WHEN o."Id" IS NOT NULL THEN (u."Nombres" || ' ' || u."Apellidos")::TEXT ELSE NULL END,
           g."Codigo"::VARCHAR(20),
           r."CostoKm"::DECIMAL(10,2),
           r."CostoBase"::DECIMAL(10,2),
           r."IdTipoUnidad",
           tu."Nombre"
    FROM   "Reserva" r
    LEFT JOIN "TipoUnidad" tu  ON tu."Id"       = r."IdTipoUnidad"
    LEFT JOIN "Unidad"     g   ON g."Id"        = r."IdUnidad"
    LEFT JOIN "Operador" o   ON o."Id"        = r."IdOperador"
    LEFT JOIN "Usuario"  u   ON o."IdUsuario" = u."Id"
    LEFT JOIN "Cliente"  c   ON c."Id"        = r."IdCliente"
    LEFT JOIN "Usuario"  u_c ON u_c."Id"      = c."IdUsuario"
    WHERE  (_EstadoOperacion      IS NULL OR r."EstadoOperacion"      = _EstadoOperacion)
      AND  (_Id                   IS NULL OR r."Id"                   = _Id)
      AND  (_FechaInicio          IS NULL OR r."FechaServicio" >= _FechaInicio)
      AND  (_FechaFin             IS NULL OR r."FechaServicio" <= _FechaFin)
      AND  (_IdOperador           IS NULL OR r."IdOperador"           = _IdOperador)
      AND  (_IdUnidad               IS NULL OR r."IdUnidad"               = _IdUnidad)
      AND  (_EstadoAdministrativo IS NULL OR r."EstadoAdministrativo" = _EstadoAdministrativo)
      AND  (_IdCliente            IS NULL OR r."IdCliente"            = _IdCliente)
      AND  (_Direccion            IS NULL OR _Direccion = '' OR r."DireccionOrigen"  ILIKE '%' || _Direccion || '%'
                                                             OR r."DireccionDestino" ILIKE '%' || _Direccion || '%')
      AND  (_NombreOperador      IS NULL OR _NombreOperador = '' OR (u."Nombres"   || ' ' || u."Apellidos")   ILIKE '%' || _NombreOperador || '%')
      AND  (_CodigoUnidad           IS NULL OR _CodigoUnidad = ''     OR g."Codigo"                                  ILIKE '%' || _CodigoUnidad     || '%')
      AND  (_NombreCliente       IS NULL OR _NombreCliente = ''  OR (u_c."Nombres" || ' ' || u_c."Apellidos") ILIKE '%' || _NombreCliente  || '%')
      AND  r."Estado" = 'ACTIVO'
    ORDER BY r."FechaServicio" DESC, r."HoraInicio" DESC, r."HoraFin" DESC, r."Id" DESC
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;


--
-- Name: fn_listreservasaliberar(integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listreservasaliberar(_idunidad integer) RETURNS TABLE("Id" integer, "FechaServicio" text, "HoraInicio" text, "NombreCliente" text, "EstadoOperacion" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r."Id",
           TO_CHAR(r."FechaServicio", 'YYYY-MM-DD'),
           TO_CHAR(r."HoraInicio",    'HH24:MI'),
           c."Empresa"::TEXT,
           r."EstadoOperacion"
    FROM   "Reserva" r
    JOIN   "Cliente" c ON c."Id" = r."IdCliente"
    WHERE  r."IdUnidad"          = _IdUnidad
      AND  r."EstadoOperacion" = 'ASIGNADO'
      AND  r."FechaServicio"  >= CURRENT_DATE
      AND  r."Estado"          = 'ACTIVO'
    ORDER BY r."FechaServicio", r."HoraInicio";
END;
$$;


--
-- Name: fn_listusuarios(character varying, integer, character varying, character varying, character varying, integer, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_listusuarios(_estado character varying DEFAULT NULL::character varying, _id integer DEFAULT NULL::integer, _nombre character varying DEFAULT NULL::character varying, _correo character varying DEFAULT NULL::character varying, _rol character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer) RETURNS TABLE("Id" integer, "Nombres" character varying, "Apellidos" character varying, "Correo" character varying, "Telefono" character varying, "Rol" character varying, "Estado" character varying, "FechaCreacion" timestamp without time zone, "FechaCreacionFormat" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT u."Id",
           u."Nombres",
           u."Apellidos",
           u."Correo",
           u."Telefono",
           u."Rol",
           u."Estado",
           u."FechaCreacion",
           (TO_CHAR(u."FechaCreacion", 'FMDD') || ' ' ||
           CASE EXTRACT(MONTH FROM u."FechaCreacion")
               WHEN 1  THEN 'ene' WHEN 2  THEN 'feb' WHEN 3  THEN 'mar'
               WHEN 4  THEN 'abr' WHEN 5  THEN 'may' WHEN 6  THEN 'jun'
               WHEN 7  THEN 'jul' WHEN 8  THEN 'ago' WHEN 9  THEN 'sep'
               WHEN 10 THEN 'oct' WHEN 11 THEN 'nov' WHEN 12 THEN 'dic'
           END || ' ' ||
           TO_CHAR(u."FechaCreacion", 'YYYY'))::VARCHAR(20)
    FROM   "Usuario" u
    WHERE  u."Rol" IN ('ADMINISTRADOR', 'STAFF')
      AND  (_Estado IS NULL OR u."Estado"    =     _Estado)
      AND  (_Id     IS NULL OR u."Id"        =     _Id)
      AND  (_Nombre IS NULL OR u."Nombres"   ILIKE '%' || _Nombre || '%'
                            OR u."Apellidos" ILIKE '%' || _Nombre || '%')
      AND  (_Correo IS NULL OR u."Correo"    ILIKE '%' || _Correo || '%')
      AND  (_Rol    IS NULL OR u."Rol"       =     _Rol)
    ORDER BY u."FechaCreacion" ASC
    LIMIT  _Tamano
    OFFSET (COALESCE(_Pagina, 1) - 1) * COALESCE(_Tamano, 0);
END;
$$;


--
-- Name: fn_loginusuario(character varying, character varying); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_loginusuario(_identificador character varying, _contrasena character varying) RETURNS TABLE("Exitoso" integer, "Mensaje" text, "Id" integer, "Alias" character varying, "Nombres" character varying, "Apellidos" character varying, "Correo" character varying, "Telefono" character varying, "Rol" character varying, "IdCliente" integer, "TarifaKmCliente" numeric, "TarifaBaseCliente" numeric, "EmpresaCliente" character varying, "IdOperador" integer, "NroLicencia" character varying, "FecVenLic" date, "ServiciosCompletados" integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_UsuarioId INT;
    v_Alias     VARCHAR(10);
    v_Nombres   VARCHAR(100);
    v_Apellidos VARCHAR(100);
    v_Correo    VARCHAR(100);
    v_Telefono  VARCHAR(50);
    v_Rol       VARCHAR(100);
    v_Estado    VARCHAR(20);
BEGIN
    SELECT u."Id",u."Alias",u."Nombres",u."Apellidos",
           u."Correo",u."Telefono",u."Rol",u."Estado"
    INTO   v_UsuarioId,v_Alias,v_Nombres,v_Apellidos,
           v_Correo,v_Telefono,v_Rol,v_Estado
    FROM   "Usuario" u
    WHERE  (
        (u."Rol" IN ('CLIENTE','OPERADOR','STAFF') AND u."Alias" = _Identificador)
        OR (u."Rol" = 'ADMINISTRADOR' AND u."Correo" = _Identificador)
    )
    AND u."Contrasena" = _Contrasena;

    IF v_UsuarioId IS NULL THEN
        RETURN QUERY SELECT 0,'Credenciales incorrectas'::TEXT,
            NULL::INT,NULL::VARCHAR(10),NULL::VARCHAR(100),NULL::VARCHAR(100),
            NULL::VARCHAR(100),NULL::VARCHAR(50),NULL::VARCHAR(100),
            NULL::INT,NULL::DECIMAL(10,2),NULL::DECIMAL(10,2),NULL::VARCHAR(100),
            NULL::INT,NULL::VARCHAR(9),NULL::DATE,NULL::INT;
        RETURN;
    END IF;

    IF v_Estado <> 'ACTIVO' THEN
        RETURN QUERY SELECT 0,'Usuario inactivo'::TEXT,
            NULL::INT,NULL::VARCHAR(10),NULL::VARCHAR(100),NULL::VARCHAR(100),
            NULL::VARCHAR(100),NULL::VARCHAR(50),NULL::VARCHAR(100),
            NULL::INT,NULL::DECIMAL(10,2),NULL::DECIMAL(10,2),NULL::VARCHAR(100),
            NULL::INT,NULL::VARCHAR(9),NULL::DATE,NULL::INT;
        RETURN;
    END IF;

    RETURN QUERY
    SELECT 1,'OK'::TEXT,
           v_UsuarioId,v_Alias,v_Nombres,v_Apellidos,
           v_Correo,v_Telefono,v_Rol,
           c."Id",c."TarifaKm",c."TarifaBase",c."Empresa",
           op."Id",
           op."NroLicencia",
           op."FecVenLic",
           (SELECT COUNT(*)::INT FROM "Reserva" r
            WHERE r."IdOperador" = op."Id"
              AND r."EstadoOperacion" = 'FINALIZADO')
    FROM   (SELECT 1) base
    LEFT JOIN "Cliente"  c  ON c."IdUsuario"  = v_UsuarioId AND v_Rol = 'CLIENTE'
    LEFT JOIN "Operador" op ON op."IdUsuario" = v_UsuarioId AND v_Rol = 'OPERADOR';
END;
$$;


--
-- Name: fn_parametrooperativo(); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_parametrooperativo() RETURNS TABLE("Id" integer, "TiempoMargenManiobra" smallint, "TiempoRetornoBase" smallint, "UmbralLargaDistancia" numeric, "TiempoTolerancia" smallint, "FechaCreacion" timestamp without time zone, "FechaActualizacion" timestamp without time zone, "CreadoPor" integer, "ActualizadoPor" integer, "Estado" character varying, "TiempoCorte" smallint, "TimerAdministrativo" smallint, "TimerCliente" smallint, "ZonaHoraria" character varying, "MinutosCerca" smallint, "MinutosMedio" smallint, "CoordLatMaps" character varying, "CoordLonMaps" character varying, "MetrosCercania" numeric, "ReservaClienteOn" boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT p."Id",p."TiempoMargenManiobra",p."TiempoRetornoBase",p."UmbralLargaDistancia",
           p."TiempoTolerancia",p."FechaCreacion",p."FechaActualizacion",
           p."CreadoPor",p."ActualizadoPor",p."Estado",p."TiempoCorte",
           p."TimerAdministrativo",p."TimerCliente",p."ZonaHoraria",
           p."MinutosCerca",p."MinutosMedio",
           p."CoordLatMaps",p."CoordLonMaps",p."MetrosCercania",
           p."ReservaClienteOn"
    FROM   "ParametroOperativo" p
    WHERE  p."Estado"='ACTIVO'
    LIMIT 1;
END;
$$;


--
-- Name: fn_proxservoperador(integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_proxservoperador(_idoperador integer) RETURNS TABLE("Id" integer, "FechaServicio" date, "HoraInicio" text, "HoraFin" text, "NomCliente" text, "FechaAbreviada" text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        rva."Id"::INT,
        rva."FechaServicio"::DATE,
        TO_CHAR(rva."HoraInicio", 'HH24:MI'),
        TO_CHAR(rva."HoraFin", 'HH24:MI'),
        nte."NomContacto"::TEXT,
        (
            CASE EXTRACT(DOW FROM rva."FechaServicio")
                WHEN 0 THEN 'Dom.'
                WHEN 1 THEN 'Lun.'
                WHEN 2 THEN 'Mar.'
                WHEN 3 THEN 'Mié.'
                WHEN 4 THEN 'Jue.'
                WHEN 5 THEN 'Vie.'
                WHEN 6 THEN 'Sáb.'
            END
            || ' ' ||
            EXTRACT(DAY FROM rva."FechaServicio")::TEXT || ' ' ||
            CASE EXTRACT(MONTH FROM rva."FechaServicio")
                WHEN 1  THEN 'Ene.'
                WHEN 2  THEN 'Feb.'
                WHEN 3  THEN 'Mar.'
                WHEN 4  THEN 'Abr.'
                WHEN 5  THEN 'May.'
                WHEN 6  THEN 'Jun.'
                WHEN 7  THEN 'Jul.'
                WHEN 8  THEN 'Ago.'
                WHEN 9  THEN 'Sep.'
                WHEN 10 THEN 'Oct.'
                WHEN 11 THEN 'Nov.'
                WHEN 12 THEN 'Dic.'
            END
            || ' ' ||
            EXTRACT(YEAR FROM rva."FechaServicio")::TEXT
        )
    FROM  "Reserva"  AS rva
    INNER JOIN "Cliente" AS nte ON rva."IdCliente" = nte."Id"
    WHERE rva."IdOperador"       = _IdOperador
      AND rva."FechaServicio"::DATE >= CURRENT_DATE
      AND rva."Estado"              = 'ACTIVO'
      AND rva."EstadoOperacion"    != 'CANCELADO'
    ORDER BY rva."FechaServicio" ASC
    LIMIT 4;

END;
$$;


--
-- Name: fn_reporteservicios(integer, integer, date, date, character varying, character varying, character varying, character varying, integer, integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_reporteservicios(_id integer DEFAULT NULL::integer, _idcliente integer DEFAULT NULL::integer, _fechadesde date DEFAULT NULL::date, _fechahasta date DEFAULT NULL::date, _estadooperacion character varying DEFAULT NULL::character varying, _estadoadministrativo character varying DEFAULT NULL::character varying, _codigo character varying DEFAULT NULL::character varying, _empresa character varying DEFAULT NULL::character varying, _pagina integer DEFAULT NULL::integer, _tamano integer DEFAULT NULL::integer, _estadodevolucion character varying DEFAULT NULL::character varying) RETURNS TABLE("Id" integer, "Cliente" text, "Costo" numeric, "Origen" text, "Destino" text, "DistanciaKm" numeric, "Fecha" text, "Hora" text, "TiempoMin" integer, "Bloques" integer, "CapacidadRequerida" integer, "Operador" text, "CodigoUnidad" text, "Estado" text, "EstadoAdministrativo" text, "FechaCompleta" text, "UnidadDetalle" text, "MotivoCancelacion" text, "CanceladoPor" text, "FechaCorta" text, "FechaPago" text, "ReferenciaPago" text, "PagoRegistradoPor" text, "RolPago" text, "EstadoDevolucion" text, "MotivoDevolucion" text, "FechaSolicitudDevolucion" text, "ObservacionDevolucion" text, "FechaResolucionDevolucion" text)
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
      -- todos los servicios activos (cualquier estado operativo): Cobranzas muestra el estado de pago de cada uno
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


--
-- Name: fn_sugerirasignacion_unidades(integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_sugerirasignacion_unidades(_idreserva integer) RETURNS TABLE("Id" integer, "Codigo" character varying, "Marca" character varying, "Modelo" character varying, "Capacidad" smallint, "UltLatitud" character varying, "UltLongitud" character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_CapacidadRequerida SMALLINT;
    v_IdTipoUnidad  INT;
    v_FechaServicio DATE;
    v_HoraInicio    TIME;
    v_HoraFin       TIME;
BEGIN
    SELECT r."CapacidadRequerida",r."IdTipoUnidad",r."FechaServicio",r."HoraInicio",r."HoraFin"
    INTO   v_CapacidadRequerida,v_IdTipoUnidad,v_FechaServicio,v_HoraInicio,v_HoraFin
    FROM   "Reserva" r WHERE r."Id" = _IdReserva;

    RETURN QUERY
    SELECT g."Id",g."Codigo",g."Marca",g."Modelo",g."Capacidad",
           ult."CoordLatDestino",ult."CoordLonDestino"
    FROM "Unidad" g
    LEFT JOIN (
        SELECT r2."CoordLatDestino",r2."CoordLonDestino",r2."IdUnidad",
               ROW_NUMBER() OVER (PARTITION BY r2."IdUnidad" ORDER BY r2."HoraFin" DESC) AS rn
        FROM   "Reserva" r2
        WHERE  r2."EstadoOperacion" != 'CANCELADO'
          AND  r2."FechaServicio"    = v_FechaServicio
          AND  r2."HoraFin"         <= v_HoraInicio
          AND  r2."Estado"           = 'ACTIVO'
    ) ult ON ult."IdUnidad" = g."Id" AND ult.rn = 1
    WHERE  g."Estado"          = 'ACTIVO'
      AND  g."EstadoOperacion" = 'OPERATIVA'
      AND  g."IdTipoUnidad"   = v_IdTipoUnidad
      AND  g."Capacidad"      >= v_CapacidadRequerida
      AND  g."FecVenDocumento"      >= v_FechaServicio
      AND  NOT EXISTS (
               SELECT 1 FROM "Reserva" r3
               WHERE  r3."IdUnidad"          = g."Id"
                 AND  r3."FechaServicio"    = v_FechaServicio
                 AND  r3."Id"             != _IdReserva
                 AND  r3."EstadoOperacion" != 'CANCELADO'
                 AND  r3."HoraInicio"      < v_HoraFin
                 AND  r3."HoraFin"         > v_HoraInicio
                 AND  r3."Estado"          = 'ACTIVO'
           );
END;
$$;


--
-- Name: fn_sugerirasignacion_operadores(integer); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_sugerirasignacion_operadores(_idreserva integer) RETURNS TABLE("Id" integer, "Nombres" character varying, "Apellidos" character varying, "UltLatitud" character varying, "UltLongitud" character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_FechaServicio DATE;
    v_HoraInicio    TIME;
    v_HoraFin       TIME;
    v_NroDia        SMALLINT;
BEGIN
    SELECT r."FechaServicio",r."HoraInicio",r."HoraFin",
           (EXTRACT(DOW FROM r."FechaServicio")::INT + 1)::SMALLINT
    INTO   v_FechaServicio,v_HoraInicio,v_HoraFin,v_NroDia
    FROM   "Reserva" r WHERE r."Id" = _IdReserva;

    RETURN QUERY
    SELECT o."Id",u."Nombres",u."Apellidos",
           ult."CoordLatDestino",ult."CoordLonDestino"
    FROM "Operador" o
    INNER JOIN "Usuario" u ON u."Id" = o."IdUsuario"
    LEFT JOIN (
        SELECT r2."CoordLatDestino",r2."CoordLonDestino",r2."IdOperador",
               ROW_NUMBER() OVER (PARTITION BY r2."IdOperador" ORDER BY r2."HoraFin" DESC) AS rn
        FROM   "Reserva" r2
        WHERE  r2."EstadoOperacion" != 'CANCELADO'
          AND  r2."FechaServicio"    = v_FechaServicio
          AND  r2."HoraFin"         <= v_HoraInicio
          AND  r2."Estado"           = 'ACTIVO'
    ) ult ON ult."IdOperador" = o."Id" AND ult.rn = 1
    WHERE  o."Estado"    = 'ACTIVO'
      AND  o."FecVenLic" >= v_FechaServicio
      AND  EXISTS (
               SELECT 1 FROM "Disponibilidad" d
               WHERE  d."IdOperador"  = o."Id"
                 AND  d."NroDia"      = v_NroDia
                 AND  d."Estado"      = 'ACTIVO'
                 AND  d."HoraInicio" <= v_HoraInicio
                 AND  d."HoraFin"    >= v_HoraFin
           )
      AND  NOT EXISTS (
               SELECT 1 FROM "Reserva" r3
               WHERE  r3."IdOperador"      = o."Id"
                 AND  r3."FechaServicio"    = v_FechaServicio
                 AND  r3."Id"             != _IdReserva
                 AND  r3."EstadoOperacion" != 'CANCELADO'
                 AND  r3."HoraInicio"      < v_HoraFin
                 AND  r3."HoraFin"         > v_HoraInicio
                 AND  r3."Estado"          = 'ACTIVO'
           );
END;
$$;


--
-- Name: fn_tarifarioglobal(); Type: FUNCTION; Schema: public
--

CREATE FUNCTION public.fn_tarifarioglobal() RETURNS TABLE("Id" integer, "TarifaBase" numeric, "TarifaKm" numeric, "Estado" character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT tg."Id", tg."TarifaBase", tg."TarifaKm", tg."Estado"
    FROM   "TarifarioGlobal" tg LIMIT 1;
END;
$$;


--
-- Name: sp_actualizarencursoreserva(integer, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_actualizarencursoreserva(IN _idreserva integer, IN _actualizadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_FechaServicio DATE;
BEGIN

    SELECT "FechaServicio" INTO v_FechaServicio
    FROM   "Reserva"
    WHERE  "Id"              = _IdReserva
      AND  "Estado"          = 'ACTIVO'
      AND  "EstadoOperacion" = 'ASIGNADO';

    IF v_FechaServicio IS NULL THEN
        _Exitoso := 0;
        _Mensaje := 'El servicio no existe o aún no se encuentra asignado';
        RETURN;
    END IF;

    /* IF CURRENT_DATE <> v_FechaServicio THEN
        _Exitoso := 0;
        _Mensaje := 'Este servicio está programado para el ' ||
                    to_char(v_FechaServicio, 'DD/MM/YYYY') ||
                    '. Solo puede iniciarse en esa fecha (hoy es ' ||
                    to_char(CURRENT_DATE, 'DD/MM/YYYY') || ')';
        RETURN;
    END IF; */

    UPDATE "Reserva"
    SET    "EstadoOperacion"    = 'ENCURSO',
           "HoraInicioReal"     = NOW(),
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdReserva;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'El servicio pasó a estar EN CURSO con éxito';

END;
$$;


--
-- Name: sp_asignardispoperador(integer, text, boolean, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_asignardispoperador(IN _idoperador integer, IN _disponibilidad text, IN _confirmar boolean, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_DispJson           JSONB;
    v_ConflictoArr       JSONB;
    v_Count              INT;
    v_ListaConflictos    TEXT;
    v_FechaCreacion      TIMESTAMP(6);
    v_CreadoPor          INT;
    v_FechaActualizacion TIMESTAMP(6);
    v_ActualizadoPor     INT;
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    -- Parsear JSON
    v_DispJson := _Disponibilidad::JSONB;

    -- Detectar reservas ASIGNADAS que quedarían fuera del nuevo horario
    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'IdReserva',     r."Id",
                'FechaServicio', to_char(r."FechaServicio", 'YYYY-MM-DD'),
                'HoraInicio',    to_char(r."HoraInicio", 'HH24:MI')
            )
        ),
        '[]'::JSONB
    )
    INTO v_ConflictoArr
    FROM "Reserva" r
    WHERE r."IdOperador"      = _IdOperador
      AND r."EstadoOperacion" = 'ASIGNADO'
      AND r."Estado"          = 'ACTIVO'
      AND NOT EXISTS (
          SELECT 1
          FROM   jsonb_array_elements(v_DispJson) jd
          WHERE  (jd->>'NroDia')::SMALLINT =
                     (EXTRACT(DOW FROM r."FechaServicio")::INT + 1)::SMALLINT
            AND  (jd->>'HoraInicio')::TIME <= r."HoraInicio"
            AND  (jd->>'HoraFin')::TIME    >= r."HoraFin"
      );

    v_Count := jsonb_array_length(v_ConflictoArr);

    -- Si hay conflictos y no se confirmó, retornar advertencia sin modificar datos
    IF v_Count > 0 AND NOT COALESCE(_Confirmar, FALSE) THEN
        SELECT string_agg(
            '• Reserva #' || (elem->>'IdReserva') ||
            ' — ' || to_char((elem->>'FechaServicio')::DATE, 'DD/MM/YYYY') ||
            ' a las ' || (elem->>'HoraInicio'),
            E'\n' ORDER BY (elem->>'FechaServicio'), (elem->>'HoraInicio')
        )
        INTO v_ListaConflictos
        FROM jsonb_array_elements(v_ConflictoArr) AS elem;

        _Exitoso := 3;
        _Mensaje := 'El operador tiene ' || v_Count ||
                       ' reserva(s) ASIGNADA(s) que quedarían fuera del nuevo horario:' || E'\n' ||
                       v_ListaConflictos || E'\n\n' ||
                       'Si continúa, dichas reservas volverán a estado RESERVADO y ' ||
                       'se liberará el operador asignado. ¿Desea continuar?';
        RETURN;
    END IF;

    -- Liberar reservas conflictivas si se confirmó
    IF v_Count > 0 THEN
        UPDATE "Reserva"
        SET    "EstadoOperacion"    = 'RESERVADO',
               "IdOperador"         = NULL,
               --"IdUnidad"             = NULL,
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"     = _ActualizadoPor
        WHERE  "IdOperador"      = _IdOperador
          AND  "EstadoOperacion" = 'ASIGNADO'
          AND  "Estado"          = 'ACTIVO'
          AND  NOT EXISTS (
              SELECT 1
              FROM   jsonb_array_elements(v_DispJson) jd
              WHERE  (jd->>'NroDia')::SMALLINT =
                         (EXTRACT(DOW FROM "Reserva"."FechaServicio")::INT + 1)::SMALLINT
                AND  (jd->>'HoraInicio')::TIME <= "Reserva"."HoraInicio"
                AND  (jd->>'HoraFin')::TIME    >= "Reserva"."HoraFin"
          );
    END IF;

    -- Recuperar auditoría del registro original más antiguo (si existe)
    -- Primera vez → FechaCreacion/CreadoPor son del momento actual
    -- Actualización → se heredan del registro eliminado más antiguo
    SELECT "FechaCreacion", "CreadoPor"
    INTO   v_FechaCreacion, v_CreadoPor
    FROM   "Disponibilidad"
    WHERE  "IdOperador" = _IdOperador
    ORDER BY "FechaCreacion" ASC
    LIMIT 1;

    IF v_FechaCreacion IS NOT NULL THEN
        -- Actualización: preservar autoría original, registrar quién actualizó
        v_FechaActualizacion := NOW();
        v_ActualizadoPor     := _ActualizadoPor;
    ELSE
        -- Primera asignación: toda la auditoría apunta a la creación actual
        v_FechaCreacion      := NOW();
        v_CreadoPor          := _ActualizadoPor;
        v_FechaActualizacion := NULL;
        v_ActualizadoPor     := NULL;
    END IF;

    -- Eliminar disponibilidad anterior
    DELETE FROM "Disponibilidad"
    WHERE  "IdOperador" = _IdOperador;

    -- Insertar nueva disponibilidad
    -- NombreDia se deriva de NroDia en el SP (Domingo=1 … Sábado=7)
    INSERT INTO "Disponibilidad" (
        "NroDia", "NombreDia", "Estado", "IdOperador",
        "FechaCreacion", "FechaActualizacion",
        "CreadoPor", "ActualizadoPor",
        "HoraInicio", "HoraFin"
    )
    SELECT
        (jd->>'NroDia')::SMALLINT,
        CASE (jd->>'NroDia')::SMALLINT
            WHEN 1 THEN 'Domingo'
            WHEN 2 THEN 'Lunes'
            WHEN 3 THEN 'Martes'
            WHEN 4 THEN 'Miércoles'
            WHEN 5 THEN 'Jueves'
            WHEN 6 THEN 'Viernes'
            WHEN 7 THEN 'Sábado'
        END,
        'ACTIVO',
        _IdOperador,
        v_FechaCreacion,
        v_FechaActualizacion,
        v_CreadoPor,
        v_ActualizadoPor,
        (jd->>'HoraInicio')::TIME,
        (jd->>'HoraFin')::TIME
    FROM   jsonb_array_elements(v_DispJson) AS jd;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'Disponibilidad actualizada correctamente.';
END;
$$;


--
-- Name: sp_asignarservicio(integer, integer, integer, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_asignarservicio(IN _idreserva integer, IN _idunidad integer, IN _idoperador integer, IN _actualizadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_FechaServicio   DATE;
    v_HoraInicio      TIME;
    v_HoraFin         TIME;
    v_EstadoOperacion VARCHAR(20);
    v_SlotInicioDT    TIMESTAMP;
    v_TiempoCorte     INT;
    v_NroDia          SMALLINT;
    v_CodigoUnidad       VARCHAR(20);
    v_NombresOp       VARCHAR(100);
    v_ApellidosOp     VARCHAR(100);
    v_IdTipoUnidad    INT;
    v_CapacidadReq    SMALLINT;
BEGIN

    LOCK TABLE "Reserva" IN SHARE ROW EXCLUSIVE MODE;

    -- 1. Leer reserva
    SELECT r."FechaServicio", r."HoraInicio", r."HoraFin", r."EstadoOperacion", r."IdTipoUnidad", r."CapacidadRequerida"
    INTO   v_FechaServicio, v_HoraInicio, v_HoraFin, v_EstadoOperacion, v_IdTipoUnidad, v_CapacidadReq
    FROM   "Reserva" r
    WHERE  r."Id"     = _IdReserva
      AND  r."Estado" = 'ACTIVO';

    IF v_FechaServicio IS NULL THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'La reserva no existe o no se encuentra activa.';
        RETURN;
    END IF;

    -- 2. Validar EstadoOperacion asignable
    IF v_EstadoOperacion IN ('CANCELADO', 'ENCURSO', 'FINALIZADO') THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'La reserva no puede asignarse porque se encuentra en estado '
                    || v_EstadoOperacion || '.';
        RETURN;
    END IF;

    v_SlotInicioDT := v_FechaServicio + v_HoraInicio;
    v_NroDia       := (EXTRACT(DOW FROM v_FechaServicio)::INT + 1)::SMALLINT;

    -- 3. Validar tiempo de corte
    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" WHERE "Estado" = 'ACTIVO';

    IF v_FechaServicio = CURRENT_DATE
       AND v_SlotInicioDT - (v_TiempoCorte || ' hours')::INTERVAL <= NOW()
    THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'No es posible asignar el servicio de las ' ||
                    to_char(v_HoraInicio,'HH24:MI:SS') ||
                    ', debe asignarse con ' || v_TiempoCorte::TEXT ||
                    ' horas de anticipación.';
        RETURN;
    END IF;

    -- 4. Leer operador
    SELECT u."Nombres", u."Apellidos"
    INTO   v_NombresOp, v_ApellidosOp
    FROM   "Operador" o
    INNER JOIN "Usuario" u ON u."Id" = o."IdUsuario"
    WHERE  o."Id" = _IdOperador;

    -- 5. Validar disponibilidad del operador
    IF NOT EXISTS (
        SELECT 1 FROM "Disponibilidad" d
        WHERE  d."IdOperador" = _IdOperador
          AND  d."NroDia"     = v_NroDia
          AND  d."Estado"     = 'ACTIVO'
          AND  d."HoraInicio" <= v_HoraInicio
          AND  d."HoraFin"    >= v_HoraFin
    ) THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El operador ' || v_NombresOp || ' ' || v_ApellidosOp ||
                    ' no tiene disponibilidad registrada para el horario ' ||
                    to_char(v_HoraInicio,'HH24:MI') || ' - ' ||
                    to_char(v_HoraFin,'HH24:MI') || '.';
        RETURN;
    END IF;

    -- 6. Leer código de la unidad
    SELECT "Codigo" INTO v_CodigoUnidad FROM "Unidad" WHERE "Id" = _IdUnidad;

    -- 6b. Validar tipo y capacidad de la unidad
    IF NOT EXISTS (
        SELECT 1 FROM "Unidad"
        WHERE  "Id"              = _IdUnidad
          AND  "Estado"          = 'ACTIVO'
          AND  "EstadoOperacion" = 'OPERATIVA'
          AND  "IdTipoUnidad"    = v_IdTipoUnidad
          AND  "Capacidad"      >= v_CapacidadReq
    ) THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'La unidad ' || COALESCE(v_CodigoUnidad, '') ||
                    ' no está operativa o no corresponde al tipo/capacidad requeridos por el servicio.';
        RETURN;
    END IF;

    -- 7. Validar conflicto de unidad
    IF EXISTS (
        SELECT 1 FROM "Reserva"
        WHERE  "IdUnidad"          = _IdUnidad
          AND  "FechaServicio"   = v_FechaServicio
          AND  "Id"             != _IdReserva
          AND  "Estado"          = 'ACTIVO'
          AND  "EstadoOperacion" != 'CANCELADO'
          AND  "HoraInicio"      < v_HoraFin
          AND  "HoraFin"         > v_HoraInicio
    ) THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'La unidad con código ' || v_CodigoUnidad ||
                    ' ya tiene asignado un servicio en el horario ' ||
                    to_char(v_HoraInicio,'HH24:MI') || ' - ' ||
                    to_char(v_HoraFin,'HH24:MI') || '.';
        RETURN;
    END IF;

    -- 8. Validar conflicto de operador
    IF EXISTS (
        SELECT 1 FROM "Reserva"
        WHERE  "IdOperador"      = _IdOperador
          AND  "FechaServicio"   = v_FechaServicio
          AND  "Id"             != _IdReserva
          AND  "Estado"          = 'ACTIVO'
          AND  "EstadoOperacion" != 'CANCELADO'
          AND  "HoraInicio"      < v_HoraFin
          AND  "HoraFin"         > v_HoraInicio
    ) THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El operador ' || v_NombresOp || ' ' || v_ApellidosOp ||
                    ' ya tiene asignado un servicio en el horario ' ||
                    to_char(v_HoraInicio,'HH24:MI') || ' - ' ||
                    to_char(v_HoraFin,'HH24:MI') || '.';
        RETURN;
    END IF;

    -- 9. Asignar
    UPDATE "Reserva"
    SET    "EstadoOperacion"    = 'ASIGNADO',
           "IdUnidad"             = _IdUnidad,
           "IdOperador"         = _IdOperador,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdReserva;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'Servicio asignado correctamente a la unidad con código ' ||
                v_CodigoUnidad || ' y operador ' ||
                v_NombresOp || ' ' || v_ApellidosOp || '.';

END;
$$;


--
-- Name: sp_cancelarreserva(integer, character varying, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_cancelarreserva(IN _id integer, IN _motivocancelacion character varying, IN _actualizadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_FechaServicio   DATE;
    v_HoraInicio      TIME;
    v_EstadoOperacion VARCHAR(20);
    v_SlotInicioDT    TIMESTAMP;
    v_TiempoCorte     INT;
BEGIN

    SELECT r."FechaServicio", r."HoraInicio", r."EstadoOperacion"
    INTO   v_FechaServicio, v_HoraInicio, v_EstadoOperacion
    FROM   "Reserva" r
    WHERE  r."Id"     = _Id
      AND  r."Estado" = 'ACTIVO'
    FOR UPDATE;

    IF v_FechaServicio IS NULL THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El servicio no existe o no se encuentra activo.';
        RETURN;
    END IF;

    IF v_EstadoOperacion IN ('CANCELADO', 'ENCURSO', 'FINALIZADO') THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El servicio no puede cancelarse porque se encuentra en estado '
                    || v_EstadoOperacion || '.';
        RETURN;
    END IF;

    v_SlotInicioDT := v_FechaServicio + v_HoraInicio;

    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" WHERE "Estado" = 'ACTIVO';

    IF v_FechaServicio = CURRENT_DATE
       AND v_SlotInicioDT - (v_TiempoCorte || ' hours')::INTERVAL <= NOW()
    THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'No es posible cancelar el servicio de las ' ||
                    to_char(v_HoraInicio,'HH24:MI:SS') ||
                    ', debe cancelarse con ' || v_TiempoCorte::TEXT ||
                    ' horas de anticipación.';
        RETURN;
    END IF;

    UPDATE "Reserva"
    SET    "EstadoOperacion"    = 'CANCELADO',
           "MotivoCancelacion"  = _MotivoCancelacion,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor,
           "IdUnidad"             = NULL,
           "IdOperador"         = NULL
    WHERE  "Id" = _Id;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'Reserva cancelada correctamente.';

END;
$$;


--
-- Name: sp_createreserva(integer, public.tipo_item_servicio[], character varying, integer, text, text, integer); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_createreserva(IN _idtimerreserva integer, IN _items public.tipo_item_servicio[], IN _rol character varying, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _horasconflicto text DEFAULT NULL::text, INOUT _id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_FechaServicio  DATE;
    v_HoraInicio     TIME;
    v_HoraFin        TIME;
    v_SlotInicioDT   TIMESTAMP;
    v_SlotFinDT      TIMESTAMP;
    v_TiempoCorte    INT;
    v_HorasExcepcion TEXT;
    v_IdReserva      INT;
    v_CreadoPor      INT;
BEGIN

    LOCK TABLE "TimerReserva" IN SHARE ROW EXCLUSIVE MODE;
    LOCK TABLE "Reserva"      IN SHARE ROW EXCLUSIVE MODE;

    IF NOT EXISTS (
        SELECT 1 FROM "TimerReserva"
        WHERE  "Id" = _IdTimerReserva
          AND  "FechaCreacion" + ("TimerExpiracion" || ' minutes')::INTERVAL > NOW()
    ) THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El tiempo de reserva ha expirado. Seleccione el horario nuevamente.';
        RETURN;
    END IF;

    SELECT tr."FechaServicio", tr."HoraInicio", tr."HoraFin"
    INTO   v_FechaServicio, v_HoraInicio, v_HoraFin
    FROM   "TimerReserva" tr WHERE tr."Id" = _IdTimerReserva;

    v_SlotInicioDT := v_FechaServicio + v_HoraInicio;
    v_SlotFinDT    := CASE WHEN v_HoraFin <= v_HoraInicio
                           THEN v_FechaServicio + v_HoraFin + INTERVAL '1 day'
                           ELSE v_FechaServicio + v_HoraFin END;

    IF _Rol <> 'ADMINISTRADOR' THEN
        SELECT string_agg(to_char(g.hora_dt::TIME,'HH24:MI'), ', ')
        INTO   v_HorasExcepcion
        FROM (
            SELECT v_SlotInicioDT + (s.n || ' hours')::INTERVAL AS hora_dt
            FROM   generate_series(0,
                       EXTRACT(EPOCH FROM (v_SlotFinDT - v_SlotInicioDT))::INT / 3600 - 1
                   ) AS s(n)
        ) g
        WHERE EXISTS (
            SELECT 1 FROM "Excepcion" e
            WHERE  e."Fecha"  = v_FechaServicio AND e."Estado" = 'ACTIVO'
              AND  g.hora_dt >= v_FechaServicio + e."TiempoInicio"
              AND  g.hora_dt <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                     THEN v_FechaServicio + e."TiempoFinal" + INTERVAL '1 day'
                                     ELSE v_FechaServicio + e."TiempoFinal" END
        );

        IF v_HorasExcepcion IS NOT NULL THEN
            ROLLBACK;
            _Exitoso        := 0;
            _Mensaje        := 'El horario seleccionado no está disponible por una excepción operativa.';
            _HorasConflicto := v_HorasExcepcion;
            RETURN;
        END IF;
    END IF;

    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" po WHERE po."Estado" = 'ACTIVO';

    IF v_FechaServicio = CURRENT_DATE
       AND v_SlotInicioDT - (v_TiempoCorte || ' hours')::INTERVAL <= NOW()
    THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'No es posible guardar la reserva a las ' ||
                    to_char(v_HoraInicio,'HH24:MI:SS') ||
                    ' horas, debe reservar con ' || v_TiempoCorte::TEXT ||
                    ' horas de anticipación a la hora de inicio del servicio';
        RETURN;
    END IF;

    INSERT INTO "Reserva" (
        "CapacidadRequerida","IdTipoUnidad","IdCliente","DireccionOrigen","CoordLatOrigen","CoordLonOrigen",
        "DireccionDestino","CoordLatDestino","CoordLonDestino","DistanciaKm",
        "TiempoEstimado","TiempoManiobra","TiempoRetorno","NroBloques",
        "CostoKm","CostoBase","EstadoOperacion","Estado","EstadoAdministrativo",
        "HoraInicio","HoraFin","FechaServicio","IdOperador",
        "FechaCreacion","FechaActualizacion","CreadoPor","ActualizadoPor","TipoHorario"
    )
    SELECT
        tr."CapacidadRequerida",tr."IdTipoUnidad",tr."IdCliente",tr."DireccionOrigen",tr."CoordLatOrigen",tr."CoordLonOrigen",
        tr."DireccionDestino",tr."CoordLatDestino",tr."CoordLonDestino",tr."DistanciaKm",
        tr."TiempoEstimado",tr."TiempoManiobra",tr."TiempoRetorno",tr."NroBloques",
        tr."CostoKm",tr."CostoBase",tr."EstadoOperacion",tr."Estado",tr."EstadoAdministrativo",
        tr."HoraInicio",tr."HoraFin",tr."FechaServicio",tr."IdOperador",
        NOW(),NULL,tr."CreadoPor",NULL,tr."TipoHorario"
    FROM "TimerReserva" tr WHERE tr."Id" = _IdTimerReserva
    RETURNING "Id" INTO v_IdReserva;

    SELECT tr."CreadoPor" INTO v_CreadoPor
    FROM   "TimerReserva" tr WHERE tr."Id" = _IdTimerReserva;

    INSERT INTO "ItemServicio" (
        "Tipo","Identificador","Descripcion","Observacion",
        "IdReserva","FechaCreacion","FechaActualizacion",
        "CreadoPor","ActualizadoPor","Estado"
    )
    SELECT v."Tipo",v."Identificador",v."Descripcion",v."Observacion",
           v_IdReserva,NOW(),NULL,v_CreadoPor,NULL,'ACTIVO'
    FROM   UNNEST(_Items) AS v;

    DELETE FROM "TimerReserva" WHERE "Id" = _IdTimerReserva;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'Reserva creada exitosamente.';
    _Id      := v_IdReserva;

END;
$$;


--
-- Name: sp_creupdcliente(integer, character varying, character varying, character varying, character varying, character varying, character varying, numeric, numeric, integer, integer, text, integer); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_creupdcliente(IN _idcliente integer, IN _alias character varying, IN _contrasena character varying, IN _empresa character varying, IN _nomcontacto character varying, IN _nrocontacto character varying, IN _correocontacto character varying, IN _tarifabase numeric, IN _tarifakm numeric, IN _creadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _idnuevo integer DEFAULT 0)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_IdUsuario INT;
BEGIN

    -- ── CREAR ──────────────────────────────────────────────────
    IF _IdCliente = 0 THEN

        -- Alias único entre usuarios activos
        IF EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Alias"  = TRIM(_Alias)
              AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe un usuario activo con el alias "' || TRIM(_Alias) || '".';
            RETURN;
        END IF;

        -- Correo único entre usuarios activos
        IF EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Correo" = TRIM(_CorreoContacto)
            AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe un usuario activo con el correo "' || TRIM(_CorreoContacto) || '".';
            RETURN;
        END IF;


        -- Insertar en Usuario con rol CLIENTE
        INSERT INTO "Usuario" (
            "Alias", "Contrasena", "Correo", "Nombres", "Apellidos",
            "Rol", "Telefono", "CreadoPor"
        ) VALUES (
            TRIM(_Alias),
            _Contrasena,
            TRIM(_CorreoContacto),
            TRIM(_NomContacto),
            '',
            'CLIENTE',
            NULLIF(TRIM(_NroContacto), ''),
            _CreadoPor
        )
        RETURNING "Id" INTO v_IdUsuario;

        -- Insertar en Cliente
        INSERT INTO "Cliente" (
            "Empresa", "NomContacto", "NroContacto", "CorreoContacto",
            "TarifaBase", "TarifaKm", "IdUsuario", "CreadoPor"
        ) VALUES (
            TRIM(_Empresa),
            TRIM(_NomContacto),
            COALESCE(NULLIF(TRIM(_NroContacto), ''), ''),
            TRIM(_CorreoContacto),
            _TarifaBase,
            _TarifaKm,
            v_IdUsuario,
            _CreadoPor
        )
        RETURNING "Id" INTO _IdNuevo;

        COMMIT;
        _Exitoso := 1;
        _Mensaje := 'Cliente creado exitosamente.';

    -- ── ACTUALIZAR ─────────────────────────────────────────────
    ELSE

        -- Verificar que el cliente existe y está activo; obtener su IdUsuario
        SELECT "IdUsuario" INTO v_IdUsuario
        FROM   "Cliente"
        WHERE  "Id"     = _IdCliente
          AND  "Estado" = 'ACTIVO';

        IF NOT FOUND THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'El cliente no existe o no está activo.';
            RETURN;
        END IF;

        -- Correo único excluyendo el usuario actual
        IF EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Correo" = TRIM(_CorreoContacto)
            AND  "Estado" = 'ACTIVO'
            AND  "Id"    <> v_IdUsuario
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe otro usuario activo con el correo "' || TRIM(_CorreoContacto) || '".';
            RETURN;
        END IF;

        -- Actualizar Usuario (Alias nunca se modifica)
        UPDATE "Usuario"
        SET    "Contrasena"         = CASE WHEN COALESCE(TRIM(_Contrasena), '') = ''
                                           THEN "Contrasena"
                                           ELSE _Contrasena
                                      END,
               "Nombres"            = TRIM(_NomContacto),
               "Correo"             = TRIM(_CorreoContacto),
               "Telefono"           = NULLIF(TRIM(_NroContacto), ''),
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"     = _CreadoPor
        WHERE  "Id" = v_IdUsuario;

        -- Actualizar Cliente
        UPDATE "Cliente"
        SET    "Empresa"            = TRIM(_Empresa),
               "NomContacto"       = TRIM(_NomContacto),
               "NroContacto"       = COALESCE(NULLIF(TRIM(_NroContacto), ''), ''),
               "CorreoContacto"    = TRIM(_CorreoContacto),
               "TarifaBase"        = _TarifaBase,
               "TarifaKm"          = _TarifaKm,
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"    = _CreadoPor
        WHERE  "Id" = _IdCliente;

        COMMIT;
        _Exitoso := 1;
        _Mensaje := 'Cliente actualizado exitosamente.';
        _IdNuevo := _IdCliente;

    END IF;

END;
$$;


--
-- Name: sp_creupdexcepcion(integer, date, character varying, time without time zone, time without time zone, character varying, integer, integer, text, integer); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_creupdexcepcion(IN _id integer, IN _fecha date, IN _motivo character varying, IN _horainicio time without time zone, IN _horafin time without time zone, IN _descripcionmotivo character varying, IN _usuarioid integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _idnuevo integer DEFAULT 0)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';
    _IdNuevo  := 0;

    -- ── CREAR ───────────────────────────────────────────────────
    IF _Id = 0 THEN

        -- Verificar solapamiento de horario en la misma fecha (solo ACTIVOS)
        IF EXISTS (
            SELECT 1 FROM "Excepcion"
            WHERE  "Fecha"   = _Fecha
              AND  "Estado"  = 'ACTIVO'
              AND  "TiempoInicio" < _HoraFin
              AND  "TiempoFinal"  > _HoraInicio
        ) THEN
            _Mensaje := 'Ya existe una excepción activa en esa fecha que se solapa con el horario indicado.';
            RETURN;
        END IF;

        INSERT INTO "Excepcion" (
            "Fecha", "Motivo", "TiempoInicio", "TiempoFinal",
            "DescripcionMotivo", "Estado", "FechaCreacion", "CreadoPor"
        )
        VALUES (
            _Fecha, _Motivo, _HoraInicio, _HoraFin,
            _DescripcionMotivo, 'ACTIVO', NOW(), _UsuarioId
        )
        RETURNING "Id" INTO _IdNuevo;

        COMMIT;
        _Exitoso := 1;
        _Mensaje  := 'Excepción registrada correctamente.';

    -- ── ACTUALIZAR ──────────────────────────────────────────────
    ELSE

        -- Verificar que la excepción existe
        IF NOT EXISTS (SELECT 1 FROM "Excepcion" WHERE "Id" = _Id) THEN
            _Mensaje := 'La excepción no existe.';
            RETURN;
        END IF;

        -- Verificar solapamiento con otras excepciones activas en la misma fecha (excluye la actual)
        IF EXISTS (
            SELECT 1 FROM "Excepcion"
            WHERE  "Fecha"   = _Fecha
              AND  "Estado"  = 'ACTIVO'
              AND  "Id"      <> _Id
              AND  "TiempoInicio" < _HoraFin
              AND  "TiempoFinal"  > _HoraInicio
        ) THEN
            _Mensaje := 'Ya existe otra excepción activa en esa fecha que se solapa con el horario indicado.';
            RETURN;
        END IF;

        UPDATE "Excepcion"
        SET    "Fecha"             = _Fecha,
               "Motivo"           = _Motivo,
               "TiempoInicio"     = _HoraInicio,
               "TiempoFinal"      = _HoraFin,
               "DescripcionMotivo" = _DescripcionMotivo,
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"   = _UsuarioId
        WHERE  "Id" = _Id;

        COMMIT;
        _Exitoso := 1;
        _Mensaje  := 'Excepción actualizada correctamente.';

    END IF;

END;
$$;


--
-- Name: sp_creupdunidad(integer, character varying, character varying, character varying, smallint, smallint, date, integer, integer, text, integer); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_creupdunidad(IN _idunidad integer, IN _codigo character varying, IN _marca character varying, IN _modelo character varying, IN _aniofabricacion smallint, IN _capacidad smallint, IN _fecvendocumento date, IN _idtipounidad integer, IN _atributos jsonb, IN _creadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _idnuevo integer DEFAULT 0)
    LANGUAGE plpgsql
    AS $$
BEGIN

    -- ── CREAR ──────────────────────────────────────────────────
    IF _IdUnidad = 0 THEN

        -- Código único entre unidades activas
        IF EXISTS (
            SELECT 1 FROM "Unidad"
            WHERE  "Codigo"  = TRIM(_Codigo)
              AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe una unidad activa con el código "' || TRIM(_Codigo) || '".';
            RETURN;
        END IF;

        INSERT INTO "Unidad" (
            "Codigo", "Marca", "Modelo", "AnioFabricacion",
            "Capacidad", "FecVenDocumento", "IdTipoUnidad", "Atributos", "CreadoPor"
        ) VALUES (
            TRIM(_Codigo), TRIM(_Marca), TRIM(_Modelo), _AnioFabricacion,
            _Capacidad, _FecVenDocumento, _IdTipoUnidad, COALESCE(_Atributos, '{}'::jsonb), _CreadoPor
        )
        RETURNING "Id" INTO _IdNuevo;

        COMMIT;
        _Exitoso := 1;
        _Mensaje := 'Unidad creada exitosamente.';

    -- ── ACTUALIZAR ─────────────────────────────────────────────
    ELSE

        -- Verificar que la unidad existe y está activa
        IF NOT EXISTS (
            SELECT 1 FROM "Unidad"
            WHERE  "Id"     = _IdUnidad
              AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'La unidad no existe o no está activa.';
            RETURN;
        END IF;

        -- Código único entre unidades activas, excluyendo la actual
        IF EXISTS (
            SELECT 1 FROM "Unidad"
            WHERE  "Codigo"  = TRIM(_Codigo)
              AND  "Estado" = 'ACTIVO'
              AND  "Id"    <> _IdUnidad
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe otra unidad activa con el código "' || TRIM(_Codigo) || '".';
            RETURN;
        END IF;

        UPDATE "Unidad"
        SET    "Codigo"              = TRIM(_Codigo),
               "Marca"              = TRIM(_Marca),
               "Modelo"             = TRIM(_Modelo),
               "AnioFabricacion"     = _AnioFabricacion,
               "Capacidad"          = _Capacidad,
               "FecVenDocumento"          = _FecVenDocumento,
               "IdTipoUnidad"       = _IdTipoUnidad,
               "Atributos"          = COALESCE(_Atributos, '{}'::jsonb),
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"     = _CreadoPor
        WHERE  "Id" = _IdUnidad;

        COMMIT;
        _Exitoso := 1;
        _Mensaje := 'Unidad actualizada exitosamente.';
        _IdNuevo := _IdUnidad;

    END IF;

END;
$$;


--
-- Name: sp_creupdusuario(integer, character varying, character varying, character varying, character varying, character varying, character varying, character varying, character varying, date, integer, integer, integer, text, integer); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_creupdusuario(IN _idusuario integer, IN _alias character varying, IN _contrasena character varying, IN _nombres character varying, IN _apellidos character varying, IN _telefono character varying, IN _correo character varying, IN _rol character varying, IN _nrolicencia character varying, IN _fecvenlic date, IN _creadopor integer, IN _actualizadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _idnuevo integer DEFAULT 0)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_IdUsuario INT;
BEGIN

    -- ── CREAR ──────────────────────────────────────────────────
    IF _IdUsuario = 0 THEN

        -- Alias único entre usuarios activos
        IF EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Alias" IS NOT NULL 
              AND "Alias"  = _Alias
              AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe un usuario activo con el alias "' || _Alias || '".';
            RETURN;
        END IF;

        -- Correo único entre usuarios activos
        IF EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Correo" = _Correo
              AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe un usuario activo con el correo"' || _Correo || '".';
            RETURN;
        END IF;

        -- Validaciones específicas por rol
        CASE _Rol
            WHEN 'OPERADOR' THEN
                IF COALESCE(TRIM(_NroLicencia), '') = '' OR _FecVenLic IS NULL THEN
                    ROLLBACK;
                    _Exitoso := 0;
                    _Mensaje := 'Para el rol OPERADOR se requieren número de licencia y fecha de vencimiento.';
                    RETURN;
                END IF;
                IF EXISTS (
                    SELECT 1 FROM "Operador"
                    WHERE  "NroLicencia" = _NroLicencia
                      AND  "Estado"      = 'ACTIVO'
                ) THEN
                    ROLLBACK;
                    _Exitoso := 0;
                    _Mensaje := 'Ya existe un operador activo con el número de licencia ' || _NroLicencia || '.';
                    RETURN;
                END IF;
            ELSE
                NULL;
        END CASE;

        -- Insertar en Usuario
        INSERT INTO "Usuario" (
            "Alias", "Contrasena", "Correo", "Nombres", "Apellidos",
            "Rol", "Telefono", "CreadoPor"
        ) VALUES (
            _Alias,
            _Contrasena,
            _Correo,
            _Nombres,
            _Apellidos,
            _Rol,
            NULLIF(TRIM(_Telefono), ''),
            _CreadoPor
        )
        RETURNING "Id" INTO v_IdUsuario;

        -- Insertar tabla derivada según rol
        CASE _Rol
            WHEN 'OPERADOR' THEN
                INSERT INTO "Operador" (
                    "NroLicencia", "FecVenLic", "IdUsuario", "CreadorPor"
                ) VALUES (
                    _NroLicencia, _FecVenLic, v_IdUsuario, _CreadoPor
                );
            ELSE
                NULL;  -- Otros roles: solo requieren registro en "Usuario"
        END CASE;

        COMMIT;
        _Exitoso := 1;
        _Mensaje := CASE _Rol
            WHEN 'OPERADOR' THEN 'Operador creado exitosamente.'
            ELSE                 'Usuario creado exitosamente.'
        END;
        _IdNuevo := v_IdUsuario;

    -- ── ACTUALIZAR ─────────────────────────────────────────────
    ELSE

        -- Verificar que el usuario existe y está activo
        IF NOT EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Id"     = _IdUsuario
              AND  "Estado" = 'ACTIVO'
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'El usuario no existe o no está activo.';
            RETURN;
        END IF;

        -- Correo único excluyendo el usuario actual
        IF EXISTS (
            SELECT 1 FROM "Usuario"
            WHERE  "Correo" = _Correo
              AND  "Estado" = 'ACTIVO'
              AND  "Id"    <> _IdUsuario
        ) THEN
            ROLLBACK;
            _Exitoso := 0;
            _Mensaje := 'Ya existe un usuario activo con el correo"' || _Correo || '".';
            RETURN;
        END IF;

        -- Validaciones específicas por rol (actualización)
        CASE _Rol
            WHEN 'OPERADOR' THEN
                IF COALESCE(TRIM(_NroLicencia), '') = '' OR _FecVenLic IS NULL THEN
                    ROLLBACK;
                    _Exitoso := 0;
                    _Mensaje := 'Para el rol OPERADOR se requieren número de licencia y fecha de vencimiento.';
                    RETURN;
                END IF;
                -- NroLicencia único entre operadores activos, excluyendo el actual
                IF EXISTS (
                    SELECT 1 FROM "Operador"
                    WHERE  "NroLicencia" = _NroLicencia
                      AND  "Estado"      = 'ACTIVO'
                      AND  "IdUsuario"  <> _IdUsuario
                ) THEN
                    ROLLBACK;
                    _Exitoso := 0;
                    _Mensaje := 'Ya existe un operador activo con el número de licencia ' || _NroLicencia || '.';
                    RETURN;
                END IF;
            ELSE
                NULL;
        END CASE;

        -- Actualizar Usuario (el Alias nunca se modifica)
        UPDATE "Usuario"
        SET    "Contrasena"         = CASE WHEN COALESCE(TRIM(_Contrasena), '') = ''
                                           THEN "Contrasena"
                                           ELSE _Contrasena
                                      END,
               "Nombres"            = _Nombres,
               "Apellidos"          = _Apellidos,
               "Telefono"           = NULLIF(TRIM(_Telefono), ''),
               "Correo"             = _Correo,
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"     = _ActualizadoPor
        WHERE  "Id" = _IdUsuario;

        -- Actualizar tabla derivada según rol
        CASE
            WHEN _Rol = 'OPERADOR' THEN
                UPDATE "Operador"
                SET    "NroLicencia"        = _NroLicencia,
                    "FecVenLic"          = _FecVenLic,
                    "FechaActualizacion" = NOW(),
                    "ActualizadoPor"     = _ActualizadoPor
                WHERE  "IdUsuario" = _IdUsuario;
            WHEN _Rol IN ('STAFF', 'ADMINISTRADOR') THEN
                UPDATE "Usuario"
                SET    "Rol" = _Rol
                WHERE  "Id" = _IdUsuario;
            ELSE
                NULL;
        END CASE;

        COMMIT;
        _Exitoso := 1;
        _Mensaje := CASE _Rol
            WHEN 'OPERADOR' THEN 'Operador actualizado exitosamente.'
            ELSE                 'Usuario actualizado exitosamente.'
        END;
        _IdNuevo := _IdUsuario;

    END IF;

END;
$$;


--
-- Name: sp_deletetimerreserva(integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_deletetimerreserva(IN _id integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM "TimerReserva" WHERE "Id" = _Id;

    IF FOUND THEN
        _Exitoso := 1;
        _Mensaje := 'Timer eliminado correctamente.';
    ELSE
        _Exitoso := 0;
        _Mensaje := 'No se encontró el timer con Id ' || _Id || '.';
    END IF;

EXCEPTION WHEN OTHERS THEN
    _Exitoso := 0;
    _Mensaje := SQLERRM;
END;
$$;


--
-- Name: sp_finalizarservicio(integer, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_finalizarservicio(IN _idreserva integer, IN _actualizadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_FechaServicio DATE;
BEGIN

    SELECT "FechaServicio" INTO v_FechaServicio
    FROM   "Reserva"
    WHERE  "Id"              = _IdReserva
      AND  "Estado"          = 'ACTIVO'
      AND  "EstadoOperacion" = 'ENCURSO';

    IF v_FechaServicio IS NULL THEN
        _Exitoso := 0;
        _Mensaje := 'El servicio no existe o aún no se encuentra en curso';
        RETURN;
    END IF;

    /* IF CURRENT_DATE <> v_FechaServicio THEN
        _Exitoso := 0;
        _Mensaje := 'Este servicio está programado para el ' ||
                    to_char(v_FechaServicio, 'DD/MM/YYYY') ||
                    '. Solo puede finalizarse en esa fecha (hoy es ' ||
                    to_char(CURRENT_DATE, 'DD/MM/YYYY') || ')';
        RETURN;
    END IF; */

    UPDATE "Reserva"
    SET    "EstadoOperacion"    = 'FINALIZADO',
           "HoraFinReal"        = NOW(),
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdReserva;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'El servicio finalizó con éxito';

END;
$$;


--
-- Name: sp_ingresotaller(integer, character varying, integer, text, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_ingresotaller(IN _idunidad integer, IN _nombreresponsable character varying, IN _kilometraje integer, IN _nota text, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que la unidad existe, está activa y en estado operativa
    IF NOT EXISTS (
        SELECT 1 FROM "Unidad"
        WHERE  "Id"              = _IdUnidad
          AND  "Estado"          = 'ACTIVO'
          AND  "EstadoOperacion" = 'OPERATIVA'
    ) THEN
        _Mensaje := 'La unidad no existe, no está activa o ya se encuentra en mantenimiento.';
        RETURN;
    END IF;

    -- Liberar reservas asignadas futuras: limpiar IdUnidad y revertir a RESERVADO
    -- Solo FechaServicio >= CURRENT_DATE; las pasadas ya se ejecutaron
    UPDATE "Reserva"
    SET    "IdUnidad"              = NULL,
           "EstadoOperacion"     = 'RESERVADO',
           "FechaActualizacion"  = NOW(),
           "ActualizadoPor"      = _ActualizadoPor
    WHERE  "IdUnidad"              = _IdUnidad
      AND  "EstadoOperacion"     = 'ASIGNADO'
      AND  "FechaServicio"      >= CURRENT_DATE
      AND  "Estado"              = 'ACTIVO';

    -- Registrar ingreso en bitácora de mantenimiento
    INSERT INTO "BitacoraMantenimiento" (
        "NombreResponsable", "Nota", "Kilometraje",
        "EstadoOperacion",   "IdUnidad", "CreadoPor"
    ) VALUES (
        TRIM(_NombreResponsable),
        NULLIF(TRIM(_Nota), ''),
        _Kilometraje,
        'ENTALLER',
        _IdUnidad,
        _ActualizadoPor
    );

    -- Cambiar EstadoOperacion de la unidad a ENTALLER
    UPDATE "Unidad"
    SET    "EstadoOperacion"     = 'ENTALLER',
           "FechaActualizacion"  = NOW(),
           "ActualizadoPor"      = _ActualizadoPor
    WHERE  "Id" = _IdUnidad;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := 'Unidad enviada a mantenimiento. Las reservas que estaban asignadas se liberaron correctamente.';
END;
$$;


--
-- Name: sp_reprogramarreserva(integer, date, time without time zone, integer, integer, character varying, integer, text, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_reprogramarreserva(IN _idreserva integer, IN _nuevafecha date, IN _nuevahorainicio time without time zone, IN _nuevonrobloques integer, IN _actualizadopor integer, IN _rol character varying, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _horasconflicto text DEFAULT NULL::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_NuevaHoraFin     TIME;
    v_SlotInicioDT     TIMESTAMP;
    v_SlotFinDT        TIMESTAMP;
    v_CapacidadRequerida    SMALLINT;
    v_EstadoOperacion  VARCHAR(20);
    v_TiempoCorte      INT;
    v_HorasExcepcion   TEXT;
    v_UnidadesDisponibles INT;
    v_MaxOcupacion     INT;
    v_IdTipoUnidad     INT;
BEGIN

    LOCK TABLE "TimerReserva" IN SHARE ROW EXCLUSIVE MODE;
    LOCK TABLE "Reserva"      IN SHARE ROW EXCLUSIVE MODE;

    v_NuevaHoraFin := _NuevaHoraInicio + (_NuevoNroBloques || ' hours')::INTERVAL;
    v_SlotInicioDT := _NuevaFecha + _NuevaHoraInicio;
    v_SlotFinDT    := _NuevaFecha + v_NuevaHoraFin;
    IF v_NuevaHoraFin <= _NuevaHoraInicio THEN
        v_SlotFinDT := v_SlotFinDT + INTERVAL '1 day';
    END IF;

    SELECT r."CapacidadRequerida", r."EstadoOperacion", r."IdTipoUnidad"
    INTO   v_CapacidadRequerida, v_EstadoOperacion, v_IdTipoUnidad
    FROM   "Reserva" r
    WHERE  r."Id"     = _IdReserva
      AND  r."Estado" = 'ACTIVO';

    IF v_CapacidadRequerida IS NULL THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El servicio no existe o no se encuentra activo.';
        RETURN;
    END IF;

    IF v_EstadoOperacion IN ('CANCELADO', 'ENCURSO', 'FINALIZADO') THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El servicio no puede reprogramarse porque se encuentra en estado '
                    || v_EstadoOperacion || '.';
        RETURN;
    END IF;

    DELETE FROM "TimerReserva"
    WHERE "FechaCreacion" + ("TimerExpiracion" || ' minutes')::INTERVAL <= NOW();

    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" WHERE "Estado" = 'ACTIVO';

    IF _NuevaFecha = CURRENT_DATE
       AND v_SlotInicioDT - (v_TiempoCorte || ' hours')::INTERVAL <= NOW()
    THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'No es posible reprogramar a las ' ||
                    to_char(_NuevaHoraInicio,'HH24:MI:SS') ||
                    ' horas, debe reprogramar con ' || v_TiempoCorte::TEXT ||
                    ' horas de anticipación a la hora de inicio del servicio.';
        RETURN;
    END IF;

    IF _Rol <> 'ADMINISTRADOR' THEN
        SELECT string_agg(to_char(g.hora_dt::TIME,'HH24:MI'), ', ')
        INTO   v_HorasExcepcion
        FROM (
            SELECT v_SlotInicioDT + (s.n || ' hours')::INTERVAL AS hora_dt
            FROM   generate_series(0,
                       EXTRACT(EPOCH FROM (v_SlotFinDT - v_SlotInicioDT))::INT / 3600 - 1
                   ) AS s(n)
        ) g
        WHERE EXISTS (
            SELECT 1 FROM "Excepcion" e
            WHERE  e."Fecha"  = _NuevaFecha AND e."Estado" = 'ACTIVO'
              AND  g.hora_dt >= _NuevaFecha + e."TiempoInicio"
              AND  g.hora_dt <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                     THEN _NuevaFecha + e."TiempoFinal" + INTERVAL '1 day'
                                     ELSE _NuevaFecha + e."TiempoFinal" END
        );

        IF v_HorasExcepcion IS NOT NULL THEN
            ROLLBACK;
            _Exitoso        := 0;
            _Mensaje        := 'El horario seleccionado no está disponible por una excepción operativa.';
            _HorasConflicto := v_HorasExcepcion;
            RETURN;
        END IF;
    END IF;

    SELECT COUNT(*)::INT INTO v_UnidadesDisponibles
    FROM   "Unidad"
    WHERE  "Unidad"."Estado" = 'ACTIVO' AND "Unidad"."EstadoOperacion" = 'OPERATIVA' AND "Unidad"."IdTipoUnidad" = v_IdTipoUnidad
      AND  "Unidad"."Capacidad" >= v_CapacidadRequerida;

    WITH
    "Horas" AS (
        SELECT v_SlotInicioDT + (s.n || ' hours')::INTERVAL AS "HoraDT"
        FROM   generate_series(0,
                   EXTRACT(EPOCH FROM (v_SlotFinDT - v_SlotInicioDT))::INT / 3600 - 1
               ) AS s(n)
    ),
    "SupplyPorNivel" AS (
        SELECT "Capacidad" AS "Lvl", COUNT(*)::INT AS "Supply"
        FROM   "Unidad" WHERE "Unidad"."Estado" = 'ACTIVO' AND "Unidad"."EstadoOperacion" = 'OPERATIVA' AND "Unidad"."IdTipoUnidad" = v_IdTipoUnidad
        GROUP BY "Capacidad"
    ),
    "HoraDemanda" AS (
        SELECT h."HoraDT", sp."Lvl", sp."Supply",
               COALESCE(r."Cnt",0) + COALESCE(t."Cnt",0) AS "Demand"
        FROM "Horas" h CROSS JOIN "SupplyPorNivel" sp
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "Reserva" rv
            WHERE  rv."FechaServicio"   = _NuevaFecha
              AND  rv."EstadoOperacion" <> 'CANCELADO'
              AND  rv."Id"             <> _IdReserva
              AND  rv."CapacidadRequerida"   = sp."Lvl"
              AND  rv."IdTipoUnidad" = v_IdTipoUnidad
              AND  h."HoraDT" >= rv."FechaServicio" + rv."HoraInicio"
              AND  h."HoraDT" <  CASE WHEN rv."HoraFin" <= rv."HoraInicio"
                                      THEN rv."FechaServicio" + rv."HoraFin" + INTERVAL '1 day'
                                      ELSE rv."FechaServicio" + rv."HoraFin" END
        ) r ON TRUE
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "TimerReserva" tr
            WHERE  tr."FechaServicio" = _NuevaFecha
              AND  tr."FechaCreacion" + (tr."TimerExpiracion" || ' minutes')::INTERVAL > NOW()
              AND  tr."CapacidadRequerida" = sp."Lvl"
              AND  tr."IdTipoUnidad" = v_IdTipoUnidad
              AND  h."HoraDT" >= tr."FechaServicio" + tr."HoraInicio"
              AND  h."HoraDT" <  CASE WHEN tr."HoraFin" <= tr."HoraInicio"
                                      THEN tr."FechaServicio" + tr."HoraFin" + INTERVAL '1 day'
                                      ELSE tr."FechaServicio" + tr."HoraFin" END
        ) t ON TRUE
    ),
    "Sufijos" AS (
        SELECT "HoraDT",
            SUM("Demand") OVER (PARTITION BY "HoraDT" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufD",
            SUM("Supply") OVER (PARTITION BY "HoraDT" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufG"
        FROM "HoraDemanda" WHERE "Lvl" < v_CapacidadRequerida
    ),
    "Overflow" AS (
        SELECT "HoraDT", GREATEST(0, MAX("SufD" - "SufG")) AS "Overflow"
        FROM   "Sufijos" GROUP BY "HoraDT"
    ),
    "DemandaDirecta" AS (
        SELECT "HoraDT", SUM("Demand") AS "DemandaK"
        FROM   "HoraDemanda" WHERE "Lvl" >= v_CapacidadRequerida GROUP BY "HoraDT"
    ),
    "OcupacionPorHora" AS (
        SELECT h."HoraDT",
               COALESCE(dd."DemandaK",0) + COALESCE(ov."Overflow",0) AS "OcupacionEfectiva"
        FROM "Horas" h
        LEFT JOIN "DemandaDirecta" dd ON dd."HoraDT" = h."HoraDT"
        LEFT JOIN "Overflow"       ov ON ov."HoraDT" = h."HoraDT"
    )
    SELECT COALESCE(MAX("OcupacionEfectiva"),0),
           string_agg(CASE WHEN "OcupacionEfectiva" >= v_UnidadesDisponibles
                           THEN to_char("HoraDT"::TIME,'HH24:MI') END, ', ')
    INTO   v_MaxOcupacion, _HorasConflicto
    FROM   "OcupacionPorHora";

    IF v_MaxOcupacion >= v_UnidadesDisponibles THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El nuevo horario no tiene disponibilidad para la carga solicitada.';
        RETURN;
    END IF;

    UPDATE "Reserva"
    SET    "FechaServicio"      = _NuevaFecha,
           "HoraInicio"         = _NuevaHoraInicio,
           "HoraFin"            = v_NuevaHoraFin,
           "NroBloques"         = _NuevoNroBloques,
           "IdUnidad"             = NULL,
           "IdOperador"         = NULL,
           "EstadoOperacion"    = 'RESERVADO',
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdReserva;

    COMMIT;
    _Exitoso        := 1;
    _Mensaje        := 'Servicio reprogramado correctamente.';
    _HorasConflicto := NULL;

END;
$$;


--
-- Name: sp_retornooperativa(integer, character varying, integer, text, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_retornooperativa(IN _idunidad integer, IN _nombreresponsable character varying, IN _kilometraje integer, IN _nota text, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que la unidad existe, está activa y en taller
    IF NOT EXISTS (
        SELECT 1 FROM "Unidad"
        WHERE  "Id"              = _IdUnidad
          AND  "Estado"          = 'ACTIVO'
          AND  "EstadoOperacion" = 'ENTALLER'
    ) THEN
        _Mensaje := 'La unidad no existe, no está activa o no se encuentra en mantenimiento.';
        RETURN;
    END IF;

    -- Registrar cierre de mantenimiento en bitácora
    INSERT INTO "BitacoraMantenimiento" (
        "NombreResponsable", "Nota", "Kilometraje",
        "EstadoOperacion",   "IdUnidad", "CreadoPor"
    ) VALUES (
        TRIM(_NombreResponsable),
        NULLIF(TRIM(_Nota), ''),
        _Kilometraje,
        'OPERATIVA',
        _IdUnidad,
        _ActualizadoPor
    );

    -- Retornar la unidad a estado operativa
    UPDATE "Unidad"
    SET    "EstadoOperacion"     = 'OPERATIVA',
           "FechaActualizacion"  = NOW(),
           "ActualizadoPor"      = _ActualizadoPor
    WHERE  "Id" = _IdUnidad;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := 'Unidad retornada a operativa correctamente.';
END;
$$;


--
-- Name: sp_updconfiguracionhorario(text, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updconfiguracionhorario(IN _horarios text, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_HorariosJson JSONB;
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    v_HorariosJson := _Horarios::JSONB;

    IF jsonb_array_length(v_HorariosJson) = 0 THEN
        _Mensaje := 'Debe enviar al menos un horario para actualizar.';
        RETURN;
    END IF;

    -- Verificar que todos los Ids existen
    IF EXISTS (
        SELECT 1
        FROM   jsonb_array_elements(v_HorariosJson) jh
        WHERE  NOT EXISTS (
            SELECT 1 FROM "ConfiguracionHorario" ch
            WHERE  ch."Id" = (jh->>'Id')::INT
        )
    ) THEN
        _Mensaje := 'Uno o más horarios enviados no fueron encontrados.';
        RETURN;
    END IF;

    -- Verificar que HoraInicio < HoraFinal en todos los registros
    IF EXISTS (
        SELECT 1
        FROM   jsonb_array_elements(v_HorariosJson) jh
        WHERE  (jh->>'HoraInicio')::TIME >= (jh->>'HoraFinal')::TIME
    ) THEN
        _Mensaje := 'La hora de inicio debe ser menor a la hora final en todos los registros.';
        RETURN;
    END IF;

    -- Actualizar todos los registros en una sola operación
    UPDATE "ConfiguracionHorario" ch
    SET    "Estado"              = (jh->>'Estado')::VARCHAR(10),
           "HoraInicio"         = (jh->>'HoraInicio')::TIME,
           "HoraFinal"          = (jh->>'HoraFinal')::TIME,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    FROM   jsonb_array_elements(v_HorariosJson) jh
    WHERE  ch."Id" = (jh->>'Id')::INT;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := 'Horarios actualizados correctamente.';
END;
$$;


--
-- Name: sp_updestadoadministrativo(character varying, integer, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updestadoadministrativo(IN _estadoadministrativo character varying, IN _idreserva integer, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que el valor recibido sea un estado administrativo válido
    IF _EstadoAdministrativo NOT IN ('PENDIENTE', 'FACTURADO', 'PAGADO') THEN
        _Mensaje := 'Estado administrativo no válido: ' || _EstadoAdministrativo || '.';
        RETURN;
    END IF;

    -- Verificar que la reserva existe, está activa y ha sido finalizada
    IF NOT EXISTS (
        SELECT 1 FROM "Reserva"
        WHERE  "Id"              = _IdReserva
          AND  "Estado"          = 'ACTIVO'
          AND  "EstadoOperacion" = 'FINALIZADO'
    ) THEN
        _Mensaje := 'La reserva no existe, no está activa o no ha sido finalizada.';
        RETURN;
    END IF;

    -- Verificar que no se intenta asignar el mismo estado actual
    IF EXISTS (
        SELECT 1 FROM "Reserva"
        WHERE  "Id"                   = _IdReserva
          AND  "EstadoAdministrativo" = _EstadoAdministrativo
    ) THEN
        _Mensaje := 'La reserva ya se encuentra en estado administrativo ' || _EstadoAdministrativo || '.';
        RETURN;
    END IF;

    -- Actualizar estado administrativo
    UPDATE "Reserva"
    SET    "EstadoAdministrativo" = _EstadoAdministrativo,
           "FechaActualizacion"   = NOW(),
           "ActualizadoPor"       = _ActualizadoPor
    WHERE  "Id" = _IdReserva;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := CASE _EstadoAdministrativo
        WHEN 'FACTURADO' THEN 'Reserva facturada correctamente.'
        WHEN 'PAGADO'    THEN 'Pago registrado correctamente.'
        ELSE                  'Estado administrativo actualizado correctamente.'
    END;
END;
$$;


--
-- Name: sp_updestadocliente(integer, character varying, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updestadocliente(IN _idcliente integer, IN _nuevoestado character varying, IN _motivo character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_IdUsuario INT;
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que el cliente existe y obtener su IdUsuario
    SELECT "IdUsuario" INTO v_IdUsuario
    FROM   "Cliente"
    WHERE  "Id" = _IdCliente;

    IF NOT FOUND THEN
        _Mensaje := 'El cliente no existe.';
        RETURN;
    END IF;

    -- Verificar que no se intenta asignar el mismo estado actual
    IF EXISTS (
        SELECT 1 FROM "Cliente"
        WHERE  "Id"     = _IdCliente
          AND  "Estado" = _NuevoEstado
    ) THEN
        _Mensaje := 'El cliente ya se encuentra en estado ' || _NuevoEstado || '.';
        RETURN;
    END IF;

    -- Actualizar estado en Cliente
    UPDATE "Cliente"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdCliente;

    -- Actualizar estado en Usuario (controla acceso a la app)
    UPDATE "Usuario"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = v_IdUsuario;

    -- Historial (motivo opcional)
    INSERT INTO "HistorialEstado" ("Entidad", "IdEntidad", "Estado", "Motivo", "CreadoPor")
    VALUES ('CLIENTE', _IdCliente, _NuevoEstado, NULLIF(TRIM(_Motivo), ''), _ActualizadoPor);

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := CASE _NuevoEstado
        WHEN 'INACTIVO' THEN 'Cliente desactivado correctamente.'
        WHEN 'ACTIVO'   THEN 'Cliente reactivado correctamente.'
        ELSE                 'Estado actualizado correctamente.'
    END;
END;
$$;


--
-- Name: sp_updestadoexcepcion(integer, character varying, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updestadoexcepcion(IN _id integer, IN _nuevoestado character varying, IN _actualizadopor integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que la excepción existe
    IF NOT EXISTS (SELECT 1 FROM "Excepcion" WHERE "Id" = _Id) THEN
        _Mensaje := 'La excepción no existe.';
        RETURN;
    END IF;

    -- Verificar que no se asigna el mismo estado actual
    IF EXISTS (
        SELECT 1 FROM "Excepcion"
        WHERE  "Id"     = _Id
          AND  "Estado" = _NuevoEstado
    ) THEN
        _Mensaje := 'La excepción ya se encuentra en estado ' || _NuevoEstado || '.';
        RETURN;
    END IF;

    UPDATE "Excepcion"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _Id;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := 'Estado de la excepción actualizado correctamente.';
END;
$$;


--
-- Name: sp_updestadounidad(integer, character varying, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updestadounidad(IN _idunidad integer, IN _nuevoestado character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que la unidad existe
    IF NOT EXISTS (
        SELECT 1 FROM "Unidad" WHERE "Id" = _IdUnidad
    ) THEN
        _Mensaje := 'La unidad no existe.';
        RETURN;
    END IF;

    -- Verificar que no se intenta asignar el mismo estado actual
    IF EXISTS (
        SELECT 1 FROM "Unidad"
        WHERE  "Id"     = _IdUnidad
          AND  "Estado" = _NuevoEstado
    ) THEN
        _Mensaje := 'La unidad ya se encuentra en estado ' || _NuevoEstado || '.';
        RETURN;
    END IF;

    UPDATE "Unidad"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdUnidad;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := CASE _NuevoEstado
        WHEN 'INACTIVO' THEN 'Unidad dada de baja correctamente.'
        WHEN 'ACTIVO'   THEN 'Unidad reactivada correctamente.'
        ELSE                 'Estado actualizado correctamente.'
    END;
END;
$$;


--
-- Name: sp_updestadooperador(integer, character varying, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updestadooperador(IN _idoperador integer, IN _nuevoestado character varying, IN _motivo character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_IdUsuario INT;
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    -- Verificar que el operador existe y obtener su IdUsuario
    SELECT "IdUsuario" INTO v_IdUsuario
    FROM   "Operador"
    WHERE  "Id" = _IdOperador;

    IF NOT FOUND THEN
        _Mensaje := 'El operador no existe.';
        RETURN;
    END IF;

    -- Verificar que no se intenta asignar el mismo estado actual
    IF EXISTS (
        SELECT 1 FROM "Operador"
        WHERE  "Id"     = _IdOperador
          AND  "Estado" = _NuevoEstado
    ) THEN
        _Mensaje := 'El operador ya se encuentra en estado ' || _NuevoEstado || '.';
        RETURN;
    END IF;

    -- Actualizar estado en Operador
    UPDATE "Operador"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdOperador;

    -- Actualizar estado en Usuario (controla acceso a app móvil)
    UPDATE "Usuario"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = v_IdUsuario;

    -- Historial (motivo opcional)
    INSERT INTO "HistorialEstado" ("Entidad", "IdEntidad", "Estado", "Motivo", "CreadoPor")
    VALUES ('OPERADOR', _IdOperador, _NuevoEstado, NULLIF(TRIM(_Motivo), ''), _ActualizadoPor);

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := CASE _NuevoEstado
        WHEN 'INACTIVO' THEN 'Operador desactivado correctamente.'
        WHEN 'ACTIVO'   THEN 'Operador reactivado correctamente.'
        ELSE                 'Estado actualizado correctamente.'
    END;
END;
$$;


--
-- Name: sp_updestadousuario(integer, character varying, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updestadousuario(IN _idusuario integer, IN _nuevoestado character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    IF NOT EXISTS (SELECT 1 FROM "Usuario" WHERE "Id" = _IdUsuario) THEN
        _Mensaje := 'El usuario no existe.';
        RETURN;
    END IF;

    IF EXISTS (
        SELECT 1 FROM "Usuario"
        WHERE  "Id"     = _IdUsuario
          AND  "Estado" = _NuevoEstado
    ) THEN
        _Mensaje := 'El usuario ya se encuentra en estado ' || _NuevoEstado || '.';
        RETURN;
    END IF;

    UPDATE "Usuario"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _IdUsuario;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := CASE _NuevoEstado
        WHEN 'INACTIVO' THEN 'Usuario dado de baja correctamente.'
        WHEN 'ACTIVO'   THEN 'Usuario reactivado correctamente.'
        ELSE                 'Estado actualizado correctamente.'
    END;
END;
$$;


--
-- Name: sp_updparametrooperativo(integer, smallint, smallint, numeric, smallint, smallint, smallint, smallint, character varying, smallint, smallint, character varying, character varying, numeric, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updparametrooperativo(IN _id integer, IN _tiempomargenmaniobra smallint, IN _tiemporetornobase smallint, IN _umbrallargadistancia numeric, IN _tiempotolerancia smallint, IN _tiempocorte smallint, IN _timeradministrativo smallint, IN _timercliente smallint, IN _zonahoraria character varying, IN _minutoscerca smallint, IN _minutosmedio smallint, IN _coordlatmaps character varying, IN _coordlonmaps character varying, IN _metroscercania numeric, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    UPDATE "ParametroOperativo"
    SET    "TiempoMargenManiobra" = _TiempoMargenManiobra,
           "TiempoRetornoBase"    = _TiempoRetornoBase,
           "UmbralLargaDistancia" = _UmbralLargaDistancia,
           "TiempoTolerancia"     = _TiempoTolerancia,
           "TiempoCorte"          = _TiempoCorte,
           "TimerAdministrativo"  = _TimerAdministrativo,
           "TimerCliente"         = _TimerCliente,
           "ZonaHoraria"          = _ZonaHoraria,
           "MinutosCerca"         = _MinutosCerca,
           "MinutosMedio"         = _MinutosMedio,
           "CoordLatMaps"         = _CoordLatMaps,
           "CoordLonMaps"         = _CoordLonMaps,
           "MetrosCercania"       = _MetrosCercania,
           "FechaActualizacion"   = NOW(),
           "ActualizadoPor"       = _ActualizadoPor
    WHERE  "Id" = _Id;

    IF NOT FOUND THEN
        _Mensaje := 'No se encontró el registro de parámetros operativos.';
        RETURN;
    END IF;

    -- NOW()/CURRENT_DATE de todas las funciones deben usar la zona horaria del negocio.
    -- Aplica a las conexiones nuevas (reinicie la API para renovar el pool).
    EXECUTE format('ALTER DATABASE %I SET timezone = %L', current_database(), _ZonaHoraria);

    _Exitoso := 1;
    _Mensaje  := 'Parámetros operativos actualizados correctamente.';
END;
$$;


--
-- Name: sp_updreservaclienteon(integer, boolean, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updreservaclienteon(IN _id integer, IN _activo boolean, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    UPDATE "ParametroOperativo"
    SET    "ReservaClienteOn"   = _Activo,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _Id;

    IF NOT FOUND THEN
        _Mensaje := 'No se encontró el registro de parámetros operativos.';
        RETURN;
    END IF;

    _Exitoso := 1;
    _Mensaje  := CASE WHEN _Activo THEN 'Reservas online activadas correctamente.'
                                   ELSE 'Reservas online suspendidas correctamente.' END;
END;
$$;


--
-- Name: sp_updtarifarioglobal(integer, numeric, numeric, integer, integer, text); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_updtarifarioglobal(IN _id integer, IN _tarifabase numeric, IN _tarifakm numeric, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    UPDATE "TarifarioGlobal"
    SET    "TarifaBase"         = _TarifaBase,
           "TarifaKm"           = _TarifaKm,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _Id;

    IF NOT FOUND THEN
        _Mensaje := 'No se encontró el tarifario global con Id ' || _Id || '.';
        RETURN;
    END IF;

    _Exitoso := 1;
    _Mensaje  := 'Tarifario global actualizado correctamente.';
END;
$$;


--
-- Name: sp_validarhorario(date, time without time zone, time without time zone, smallint, integer, integer, integer, text, character varying, character varying, text, character varying, character varying, numeric, integer, integer, integer, integer, numeric, numeric, smallint, character varying, character varying, character varying, timestamp without time zone, character varying, character varying, integer, text, text, integer); Type: PROCEDURE; Schema: public
--

CREATE PROCEDURE public.sp_validarhorario(IN _fechaservicio date, IN _horainicio time without time zone, IN _horafin time without time zone, IN _capacidadrequerida smallint, IN _idtipounidad integer, IN _idcliente integer, IN _idoperador integer, IN _creadopor integer, IN _direccionorigen text, IN _coordlatorigen character varying, IN _coordlonorigen character varying, IN _direcciondestino text, IN _coordlatdestino character varying, IN _coordlondestino character varying, IN _distanciakm numeric, IN _tiempoestimado integer, IN _tiempomaniobra integer, IN _tiemporetorno integer, IN _nrobloques integer, IN _costokm numeric, IN _costobase numeric, IN _timerexpiracion smallint, IN _estadooperacion character varying, IN _estadoadministrativo character varying, IN _estado character varying, IN _fechacreacion timestamp without time zone, IN _rol character varying, IN _tipohorario character varying, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _horasconflicto text DEFAULT NULL::text, INOUT _id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_SlotInicioDT     TIMESTAMP;
    v_SlotFinDT        TIMESTAMP;
    v_TiempoCorte      INT;
    v_HorasExcepcion   TEXT;
    v_UnidadesDisponibles INT;
    v_MaxOcupacion     INT;
BEGIN

    LOCK TABLE "TimerReserva" IN SHARE ROW EXCLUSIVE MODE;
    LOCK TABLE "Reserva"      IN SHARE ROW EXCLUSIVE MODE;

    v_SlotInicioDT := _FechaServicio + _HoraInicio;
    v_SlotFinDT    := CASE WHEN _HoraFin <= _HoraInicio
                           THEN _FechaServicio + _HoraFin + INTERVAL '1 day'
                           ELSE _FechaServicio + _HoraFin END;

    DELETE FROM "TimerReserva"
    WHERE "FechaCreacion" + ("TimerExpiracion" || ' minutes')::INTERVAL <= NOW();

    SELECT "TiempoCorte" INTO v_TiempoCorte
    FROM   "ParametroOperativo" po WHERE po."Estado" = 'ACTIVO';

    IF _FechaServicio = CURRENT_DATE
       AND v_SlotInicioDT - (v_TiempoCorte || ' hours')::INTERVAL <= NOW()
    THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'No es posible reservar a las ' ||
                    to_char(_HoraInicio,'HH24:MI:SS') ||
                    ' horas, debe reservar con ' || v_TiempoCorte::TEXT ||
                    ' horas de anticipación a la hora de inicio del servicio';
        RETURN;
    END IF;

    IF _Rol <> 'ADMINISTRADOR' THEN
        SELECT string_agg(to_char(g.hora_dt::TIME,'HH24:MI'), ', ')
        INTO   v_HorasExcepcion
        FROM (
            SELECT v_SlotInicioDT + (s.n || ' hours')::INTERVAL AS hora_dt
            FROM   generate_series(0,
                       EXTRACT(EPOCH FROM (v_SlotFinDT - v_SlotInicioDT))::INT / 3600 - 1
                   ) AS s(n)
        ) g
        WHERE EXISTS (
            SELECT 1 FROM "Excepcion" e
            WHERE  e."Fecha"  = _FechaServicio AND e."Estado" = 'ACTIVO'
              AND  g.hora_dt >= _FechaServicio + e."TiempoInicio"
              AND  g.hora_dt <  CASE WHEN e."TiempoFinal" <= e."TiempoInicio"
                                     THEN _FechaServicio + e."TiempoFinal" + INTERVAL '1 day'
                                     ELSE _FechaServicio + e."TiempoFinal" END
        );

        IF v_HorasExcepcion IS NOT NULL THEN
            ROLLBACK;
            _Exitoso        := 0;
            _Mensaje        := 'El horario seleccionado no está disponible por una excepción operativa.';
            _HorasConflicto := v_HorasExcepcion;
            RETURN;
        END IF;
    END IF;

    SELECT COUNT(*)::INT INTO v_UnidadesDisponibles
    FROM   "Unidad"
    WHERE  "Unidad"."Estado" = 'ACTIVO' AND "Unidad"."EstadoOperacion" = 'OPERATIVA' AND "Unidad"."IdTipoUnidad" = _IdTipoUnidad
      AND  "Unidad"."Capacidad" >= _CapacidadRequerida;

    WITH
    "Horas" AS (
        SELECT v_SlotInicioDT + (s.n || ' hours')::INTERVAL AS "HoraDT"
        FROM   generate_series(0,
                   EXTRACT(EPOCH FROM (v_SlotFinDT - v_SlotInicioDT))::INT / 3600 - 1
               ) AS s(n)
    ),
    "SupplyPorNivel" AS (
        SELECT "Capacidad" AS "Lvl", COUNT(*)::INT AS "Supply"
        FROM   "Unidad" WHERE "Unidad"."Estado" = 'ACTIVO' AND "Unidad"."EstadoOperacion" = 'OPERATIVA' AND "Unidad"."IdTipoUnidad" = _IdTipoUnidad
        GROUP BY "Capacidad"
    ),
    "HoraDemanda" AS (
        SELECT h."HoraDT", sp."Lvl", sp."Supply",
               COALESCE(r."Cnt",0) + COALESCE(t."Cnt",0) AS "Demand"
        FROM "Horas" h CROSS JOIN "SupplyPorNivel" sp
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "Reserva" rv
            WHERE  rv."FechaServicio"   = _FechaServicio
              AND  rv."EstadoOperacion" <> 'CANCELADO'
              AND  rv."CapacidadRequerida"   = sp."Lvl"
              AND  rv."IdTipoUnidad" = _IdTipoUnidad
              AND  h."HoraDT" >= rv."FechaServicio" + rv."HoraInicio"
              AND  h."HoraDT" <  CASE WHEN rv."HoraFin" <= rv."HoraInicio"
                                      THEN rv."FechaServicio" + rv."HoraFin" + INTERVAL '1 day'
                                      ELSE rv."FechaServicio" + rv."HoraFin" END
        ) r ON TRUE
        LEFT JOIN LATERAL (
            SELECT COUNT(*)::INT AS "Cnt" FROM "TimerReserva" tr
            WHERE  tr."FechaServicio" = _FechaServicio
              AND  tr."FechaCreacion" + (tr."TimerExpiracion" || ' minutes')::INTERVAL > NOW()
              AND  tr."CapacidadRequerida" = sp."Lvl"
              AND  tr."IdTipoUnidad" = _IdTipoUnidad
              AND  h."HoraDT" >= tr."FechaServicio" + tr."HoraInicio"
              AND  h."HoraDT" <  CASE WHEN tr."HoraFin" <= tr."HoraInicio"
                                      THEN tr."FechaServicio" + tr."HoraFin" + INTERVAL '1 day'
                                      ELSE tr."FechaServicio" + tr."HoraFin" END
        ) t ON TRUE
    ),
    "Sufijos" AS (
        SELECT "HoraDT",
            SUM("Demand") OVER (PARTITION BY "HoraDT" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufD",
            SUM("Supply") OVER (PARTITION BY "HoraDT" ORDER BY "Lvl" DESC ROWS UNBOUNDED PRECEDING) AS "SufG"
        FROM "HoraDemanda" WHERE "Lvl" < _CapacidadRequerida
    ),
    "Overflow" AS (
        SELECT "HoraDT", GREATEST(0, MAX("SufD" - "SufG")) AS "Overflow"
        FROM   "Sufijos" GROUP BY "HoraDT"
    ),
    "DemandaDirecta" AS (
        SELECT "HoraDT", SUM("Demand") AS "DemandaK"
        FROM   "HoraDemanda" WHERE "Lvl" >= _CapacidadRequerida GROUP BY "HoraDT"
    ),
    "OcupacionPorHora" AS (
        SELECT h."HoraDT",
               COALESCE(dd."DemandaK",0) + COALESCE(ov."Overflow",0) AS "OcupacionEfectiva"
        FROM "Horas" h
        LEFT JOIN "DemandaDirecta" dd ON dd."HoraDT" = h."HoraDT"
        LEFT JOIN "Overflow"       ov ON ov."HoraDT" = h."HoraDT"
    )
    SELECT COALESCE(MAX("OcupacionEfectiva"),0),
           string_agg(CASE WHEN "OcupacionEfectiva" >= v_UnidadesDisponibles
                           THEN to_char("HoraDT"::TIME,'HH24:MI') END, ', ')
    INTO   v_MaxOcupacion, _HorasConflicto
    FROM   "OcupacionPorHora";

    IF v_MaxOcupacion >= v_UnidadesDisponibles THEN
        ROLLBACK;
        _Exitoso := 0;
        _Mensaje := 'El horario seleccionado ya no tiene disponibilidad.';
        RETURN;
    END IF;

    INSERT INTO "TimerReserva" (
        "CapacidadRequerida","IdTipoUnidad","IdCliente","DireccionOrigen","CoordLatOrigen","CoordLonOrigen",
        "DireccionDestino","CoordLatDestino","CoordLonDestino","DistanciaKm",
        "TiempoEstimado","TiempoManiobra","TiempoRetorno","NroBloques",
        "CostoKm","CostoBase","EstadoOperacion","Estado","EstadoAdministrativo",
        "HoraInicio","HoraFin","FechaServicio","IdOperador",
        "FechaCreacion","FechaActualizacion","CreadoPor","ActualizadoPor",
        "TimerExpiracion","TipoHorario"
    ) VALUES (
        _CapacidadRequerida,_IdTipoUnidad,_IdCliente,_DireccionOrigen,_CoordLatOrigen,_CoordLonOrigen,
        _DireccionDestino,_CoordLatDestino,_CoordLonDestino,_DistanciaKm,
        _TiempoEstimado,_TiempoManiobra,_TiempoRetorno,_NroBloques,
        _CostoKm,_CostoBase,_EstadoOperacion,_Estado,_EstadoAdministrativo,
        _HoraInicio,_HoraFin,_FechaServicio,_IdOperador,
        _FechaCreacion,NULL,_CreadoPor,NULL,
        _TimerExpiracion,_TipoHorario
    )
    RETURNING "Id" INTO _Id;

    COMMIT;
    _Exitoso := 1;
    _Mensaje := 'Horario bloqueado temporalmente.';

END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: BitacoraMantenimiento; Type: TABLE; Schema: public
--

CREATE TABLE public."BitacoraMantenimiento" (
    "Id" integer NOT NULL,
    "NombreResponsable" character varying(50) NOT NULL,
    "Nota" text,
    "Kilometraje" integer NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "IdUnidad" integer NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "EstadoOperacion" character varying(20) DEFAULT 'ENTALLER'::character varying NOT NULL,
    CONSTRAINT "CK_BitacoraMantenimiento_EstadoOperacion" CHECK ((("EstadoOperacion")::text = ANY (ARRAY[('ENTALLER'::character varying)::text, ('OPERATIVA'::character varying)::text]))),
    CONSTRAINT ck_bitacoramantenimiento_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: BitacoraMantenimiento_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."BitacoraMantenimiento" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."BitacoraMantenimiento_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Cliente; Type: TABLE; Schema: public
--

CREATE TABLE public."Cliente" (
    "Id" integer NOT NULL,
    "Empresa" character varying(100) NOT NULL,
    "NomContacto" character varying(100) NOT NULL,
    "NroContacto" character varying(20) NOT NULL,
    "CorreoContacto" character varying(100) NOT NULL,
    "TarifaBase" numeric(10,2) NOT NULL,
    "TarifaKm" numeric(10,2) NOT NULL,
    "Estado" character varying(20) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "IdUsuario" integer NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT ck_cliente_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: Cliente_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Cliente" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Cliente_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ConfiguracionHorario; Type: TABLE; Schema: public
--

CREATE TABLE public."ConfiguracionHorario" (
    "Id" integer NOT NULL,
    "NroDia" smallint NOT NULL,
    "NombreDia" character varying(9) NOT NULL,
    "HoraInicio" time(6) without time zone NOT NULL,
    "HoraFinal" time(6) without time zone NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "Rol" character varying(20) DEFAULT 'ADMINISTRADOR'::character varying,
    CONSTRAINT chk_configuracionhorario_rol CHECK ((("Rol")::text = ANY (ARRAY[('ADMINISTRADOR'::character varying)::text, ('STAFF'::character varying)::text, ('CLIENTE'::character varying)::text, ('OPERADOR'::character varying)::text]))),
    CONSTRAINT ck_configuracionhorario_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: ConfiguracionHorario_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."ConfiguracionHorario" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."ConfiguracionHorario_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Disponibilidad; Type: TABLE; Schema: public
--

CREATE TABLE public."Disponibilidad" (
    "Id" integer NOT NULL,
    "NroDia" smallint NOT NULL,
    "NombreDia" character varying(9) NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "IdOperador" integer NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "HoraInicio" time(6) without time zone NOT NULL,
    "HoraFin" time(6) without time zone NOT NULL,
    CONSTRAINT ck_disponibilidad_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: Disponibilidad_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Disponibilidad" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Disponibilidad_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Excepcion; Type: TABLE; Schema: public
--

CREATE TABLE public."Excepcion" (
    "Id" integer NOT NULL,
    "Fecha" date NOT NULL,
    "Motivo" character varying(50) NOT NULL,
    "TiempoInicio" time(6) without time zone NOT NULL,
    "TiempoFinal" time(6) without time zone NOT NULL,
    "DescripcionMotivo" character varying(100) NOT NULL,
    "Estado" character varying(20) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT ck_excepcion_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: Excepcion_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Excepcion" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Excepcion_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Unidad; Type: TABLE; Schema: public
--

CREATE TABLE public."Unidad" (
    "Id" integer NOT NULL,
    "Codigo" character varying(20) NOT NULL,
    "IdTipoUnidad" integer NOT NULL,
    "Marca" character varying(50) NOT NULL,
    "Modelo" character varying(50) NOT NULL,
    "Capacidad" smallint NOT NULL,
    "FecVenDocumento" date NOT NULL,
    "Estado" character varying(20) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "EstadoOperacion" character varying(20) DEFAULT 'OPERATIVA'::character varying NOT NULL,
    "AnioFabricacion" smallint NOT NULL,
    "Atributos" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT ck_unidad_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text]))),
    CONSTRAINT ck_unidad_estadooperacion CHECK ((("EstadoOperacion")::text = ANY (ARRAY[('OPERATIVA'::character varying)::text, ('ENTALLER'::character varying)::text])))
);


--
-- Name: TABLE "Unidad"; Type: COMMENT; Schema: public
--

COMMENT ON TABLE public."Unidad" IS 'EstadoOperacion: ''operativa'',''entaller''';


--
-- Name: COLUMN "Unidad"."EstadoOperacion"; Type: COMMENT; Schema: public
--

COMMENT ON COLUMN public."Unidad"."EstadoOperacion" IS 'EstadoOperacion: ''operativa'',''entaller''';


--
-- Name: Unidad_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Unidad" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Unidad_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Operador; Type: TABLE; Schema: public
--

CREATE TABLE public."Operador" (
    "Id" integer NOT NULL,
    "NroLicencia" character varying(9) NOT NULL,
    "FecVenLic" date NOT NULL,
    "IdUsuario" integer NOT NULL,
    "Estado" character varying(20) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now(),
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadorPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT ck_operador_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: Operador_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Operador" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Operador_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ParametroOperativo; Type: TABLE; Schema: public
--

CREATE TABLE public."ParametroOperativo" (
    "Id" integer NOT NULL,
    "TiempoMargenManiobra" smallint NOT NULL,
    "TiempoRetornoBase" smallint NOT NULL,
    "UmbralLargaDistancia" numeric(10,2) NOT NULL,
    "TiempoTolerancia" smallint NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "TiempoCorte" smallint NOT NULL,
    "TimerAdministrativo" smallint NOT NULL,
    "TimerCliente" smallint NOT NULL,
    "ZonaHoraria" character varying(50) DEFAULT 'America/Lima'::character varying NOT NULL,
    "MinutosCerca" smallint DEFAULT 15 NOT NULL,
    "MinutosMedio" smallint DEFAULT 35 NOT NULL,
    "CoordLatMaps" character varying(20) DEFAULT ''::character varying NOT NULL,
    "CoordLonMaps" character varying(20) DEFAULT ''::character varying NOT NULL,
    "MetrosCercania" numeric(10,2) DEFAULT 0 NOT NULL,
    "ReservaClienteOn" boolean DEFAULT true NOT NULL,
    CONSTRAINT ck_parametrooperativo_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: ParametroOperativo_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."ParametroOperativo" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."ParametroOperativo_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Reserva; Type: TABLE; Schema: public
--

CREATE TABLE public."Reserva" (
    "Id" integer NOT NULL,
    "CapacidadRequerida" smallint NOT NULL,
    "IdTipoUnidad" integer NOT NULL,
    "IdCliente" integer NOT NULL,
    "DireccionOrigen" text NOT NULL,
    "CoordLatOrigen" character varying(20) NOT NULL,
    "CoordLonOrigen" character varying(20) NOT NULL,
    "DireccionDestino" text NOT NULL,
    "CoordLatDestino" character varying(20) NOT NULL,
    "CoordLonDestino" character varying(20) NOT NULL,
    "DistanciaKm" numeric(10,2) NOT NULL,
    "TiempoEstimado" integer NOT NULL,
    "TiempoManiobra" integer NOT NULL,
    "TiempoRetorno" integer NOT NULL,
    "NroBloques" integer NOT NULL,
    "CostoKm" numeric(10,2) NOT NULL,
    "CostoBase" numeric(10,2) NOT NULL,
    "EstadoOperacion" character varying(50) DEFAULT 'RESERVADO'::character varying NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "EstadoAdministrativo" character varying(50) DEFAULT 'PENDIENTE'::character varying NOT NULL,
    "HoraInicio" time(6) without time zone NOT NULL,
    "HoraFin" time(6) without time zone NOT NULL,
    "FechaServicio" date NOT NULL,
    "IdOperador" integer,
    "IdUnidad" integer,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "TipoHorario" character varying(50),
    "MotivoCancelacion" character varying(255),
    "HoraInicioReal" timestamp without time zone,
    "HoraFinReal" timestamp without time zone,
    "FechaPago" timestamp(6) without time zone,
    "ReferenciaPago" character varying(100),
    "PagoRegistradoPor" integer,
    "RolPago" character varying(20),
    "EstadoDevolucion" character varying(20),
    "MotivoDevolucion" character varying(250),
    "FechaSolicitudDevolucion" timestamp(6) without time zone,
    "ObservacionDevolucion" character varying(250),
    "FechaResolucionDevolucion" timestamp(6) without time zone,
    "DevolucionResueltaPor" integer,
    "TiempoReal" integer GENERATED ALWAYS AS (
CASE
    WHEN (("HoraFinReal" IS NOT NULL) AND ("HoraInicioReal" IS NOT NULL)) THEN ((EXTRACT(epoch FROM ("HoraFinReal" - "HoraInicioReal")) / (60)::numeric))::integer
    ELSE NULL::integer
END) STORED,
    CONSTRAINT ck_reserva_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text]))),
    CONSTRAINT ck_reserva_estadodevolucion CHECK (("EstadoDevolucion" IS NULL) OR (("EstadoDevolucion")::text = ANY (ARRAY['SOLICITADA'::text, 'APROBADA'::text, 'RECHAZADA'::text]))),
    CONSTRAINT ck_reserva_estadoadministrativo CHECK ((("EstadoAdministrativo")::text = ANY (ARRAY[('PENDIENTE'::character varying)::text, ('FACTURADO'::character varying)::text, ('PAGADO'::character varying)::text]))),
    CONSTRAINT ck_reserva_estadooperacion CHECK ((("EstadoOperacion")::text = ANY (ARRAY[('RESERVADO'::character varying)::text, ('ASIGNADO'::character varying)::text, ('ENCURSO'::character varying)::text, ('FINALIZADO'::character varying)::text, ('CANCELADO'::character varying)::text])))
);


--
-- Name: COLUMN "Reserva"."EstadoOperacion"; Type: COMMENT; Schema: public
--

COMMENT ON COLUMN public."Reserva"."EstadoOperacion" IS 'EstadoOperacion=''Reservado'',''Asignado'',''EnCurso'',''Finalizado'',''Cancelado''';


--
-- Name: COLUMN "Reserva"."EstadoAdministrativo"; Type: COMMENT; Schema: public
--

COMMENT ON COLUMN public."Reserva"."EstadoAdministrativo" IS 'EstadoAdministrativo=''Pendiente'',''Facturado'',''Pagado''';


--
-- Name: Reserva_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Reserva" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Reserva_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: TarifarioGlobal; Type: TABLE; Schema: public
--

CREATE TABLE public."TarifarioGlobal" (
    "Id" integer NOT NULL,
    "TarifaBase" numeric(10,2) NOT NULL,
    "TarifaKm" numeric(10,2) NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    CONSTRAINT ck_tarifarioglobal_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: TarifarioGlobal_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."TarifarioGlobal" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."TarifarioGlobal_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: TimerReserva; Type: TABLE; Schema: public
--

CREATE TABLE public."TimerReserva" (
    "Id" integer NOT NULL,
    "CapacidadRequerida" smallint NOT NULL,
    "IdTipoUnidad" integer NOT NULL,
    "IdCliente" integer NOT NULL,
    "DireccionOrigen" text NOT NULL,
    "CoordLatOrigen" character varying(20) NOT NULL,
    "CoordLonOrigen" character varying(20) NOT NULL,
    "DireccionDestino" text NOT NULL,
    "CoordLatDestino" character varying(20) NOT NULL,
    "CoordLonDestino" character varying(20) NOT NULL,
    "DistanciaKm" numeric(10,2) NOT NULL,
    "TiempoEstimado" integer NOT NULL,
    "TiempoManiobra" integer NOT NULL,
    "TiempoRetorno" integer NOT NULL,
    "NroBloques" integer NOT NULL,
    "CostoKm" numeric(10,2) NOT NULL,
    "CostoBase" numeric(10,2) NOT NULL,
    "EstadoOperacion" character varying(50) DEFAULT 'RESERVADO'::character varying NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "EstadoAdministrativo" character varying(50) DEFAULT 'PENDIENTE'::character varying NOT NULL,
    "HoraInicio" time(6) without time zone NOT NULL,
    "HoraFin" time(6) without time zone NOT NULL,
    "FechaServicio" date NOT NULL,
    "IdOperador" integer,
    "IdUnidad" integer,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "TimerExpiracion" smallint NOT NULL,
    "TipoHorario" character varying(50) NOT NULL,
    CONSTRAINT ck_reserva_estado_0 CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text]))),
    CONSTRAINT ck_reserva_estadoadministrativo_0 CHECK ((("EstadoAdministrativo")::text = ANY (ARRAY[('PENDIENTE'::character varying)::text, ('FACTURADO'::character varying)::text, ('PAGADO'::character varying)::text]))),
    CONSTRAINT ck_reserva_estadooperacion_0 CHECK ((("EstadoOperacion")::text = ANY (ARRAY[('RESERVADO'::character varying)::text, ('ASIGNADO'::character varying)::text, ('ENCURSO'::character varying)::text, ('FINALIZADO'::character varying)::text, ('CANCELADO'::character varying)::text])))
);


--
-- Name: COLUMN "TimerReserva"."EstadoOperacion"; Type: COMMENT; Schema: public
--

COMMENT ON COLUMN public."TimerReserva"."EstadoOperacion" IS 'EstadoOperacion=''Reservado'',''Asignado'',''EnCurso'',''Finalizado'',''Cancelado''';


--
-- Name: COLUMN "TimerReserva"."EstadoAdministrativo"; Type: COMMENT; Schema: public
--

COMMENT ON COLUMN public."TimerReserva"."EstadoAdministrativo" IS 'EstadoAdministrativo=''Pendiente'',''Facturado'',''Pagado''';


--
-- Name: TimerReserva_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."TimerReserva" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."TimerReserva_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: TimerItemServicio; Type: TABLE; Schema: public
--

CREATE TABLE public."TimerItemServicio" (
    "Id" integer NOT NULL,
    "Tipo" character varying(100) NOT NULL,
    "Descripcion" character varying(200),
    "Identificador" character varying(30),
    "Observacion" character varying(100),
    "IdTimerReserva" integer NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    CONSTRAINT ck_itemservicio_estado_0 CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: TimerItemServicio_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."TimerItemServicio" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."TimerItemServicio_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: Usuario; Type: TABLE; Schema: public
--

CREATE TABLE public."Usuario" (
    "Id" integer NOT NULL,
    "Alias" character varying(10),
    "Contrasena" character varying(100) NOT NULL,
    "Correo" character varying(100) NOT NULL,
    "Nombres" character varying(100) NOT NULL,
    "Apellidos" character varying(100) NOT NULL,
    "Rol" character varying(100) DEFAULT 'CLIENTE'::character varying NOT NULL,
    "Estado" character varying(20) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "Telefono" character varying(50) NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT ck_usuario_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text]))),
    CONSTRAINT ck_usuario_rol CHECK ((("Rol")::text = ANY (ARRAY[('ADMINISTRADOR'::character varying)::text, ('STAFF'::character varying)::text, ('CLIENTE'::character varying)::text, ('OPERADOR'::character varying)::text])))
);


--
-- Name: COLUMN "Usuario"."Rol"; Type: COMMENT; Schema: public
--

COMMENT ON COLUMN public."Usuario"."Rol" IS 'Rol=''Administador'',''Staff'',''Cliente'',''Operador''';


--
-- Name: Usuario_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."Usuario" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."Usuario_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ItemServicio; Type: TABLE; Schema: public
--

CREATE TABLE public."ItemServicio" (
    "Id" integer NOT NULL,
    "Tipo" character varying(100) NOT NULL,
    "Descripcion" character varying(200),
    "Identificador" character varying(30),
    "Observacion" character varying(100),
    "IdReserva" integer NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    CONSTRAINT ck_itemservicio_estado CHECK ((("Estado")::text = ANY (ARRAY[('ACTIVO'::character varying)::text, ('INACTIVO'::character varying)::text])))
);


--
-- Name: ItemServicio_Id_seq; Type: SEQUENCE; Schema: public
--

ALTER TABLE public."ItemServicio" ALTER COLUMN "Id" ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public."ItemServicio_Id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: BitacoraMantenimiento pk_bitacoramantenimiento; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."BitacoraMantenimiento"
    ADD CONSTRAINT pk_bitacoramantenimiento PRIMARY KEY ("Id");


--
-- Name: Cliente pk_cliente; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Cliente"
    ADD CONSTRAINT pk_cliente PRIMARY KEY ("Id");


--
-- Name: ConfiguracionHorario pk_configuracionhorario; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."ConfiguracionHorario"
    ADD CONSTRAINT pk_configuracionhorario PRIMARY KEY ("Id");


--
-- Name: Disponibilidad pk_disponibilidad; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Disponibilidad"
    ADD CONSTRAINT pk_disponibilidad PRIMARY KEY ("Id");


--
-- Name: Excepcion pk_excepcion; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Excepcion"
    ADD CONSTRAINT pk_excepcion PRIMARY KEY ("Id");


--
-- Name: Unidad pk_unidad; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Unidad"
    ADD CONSTRAINT pk_unidad PRIMARY KEY ("Id");


--
-- Name: Operador pk_operador; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Operador"
    ADD CONSTRAINT pk_operador PRIMARY KEY ("Id");


--
-- Name: ParametroOperativo pk_parametrooperativo; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."ParametroOperativo"
    ADD CONSTRAINT pk_parametrooperativo PRIMARY KEY ("Id");


--
-- Name: Reserva pk_reserva; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Reserva"
    ADD CONSTRAINT pk_reserva PRIMARY KEY ("Id");


--
-- Name: TimerReserva pk_reserva_0; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerReserva"
    ADD CONSTRAINT pk_reserva_0 PRIMARY KEY ("Id");


--
-- Name: TarifarioGlobal pk_tarifarioglobal; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TarifarioGlobal"
    ADD CONSTRAINT pk_tarifarioglobal PRIMARY KEY ("Id");


--
-- Name: Usuario pk_usuario; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Usuario"
    ADD CONSTRAINT pk_usuario PRIMARY KEY ("Id");


--
-- Name: ItemServicio pk_itemservicio; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."ItemServicio"
    ADD CONSTRAINT pk_itemservicio PRIMARY KEY ("Id");


--
-- Name: TimerItemServicio pk_itemservicio_0; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerItemServicio"
    ADD CONSTRAINT pk_itemservicio_0 PRIMARY KEY ("Id");


--
-- Name: Cliente unq_cliente_idusuario; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Cliente"
    ADD CONSTRAINT unq_cliente_idusuario UNIQUE ("IdUsuario");


--
-- Name: Operador unq_operador_idusuario; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Operador"
    ADD CONSTRAINT unq_operador_idusuario UNIQUE ("IdUsuario");


--
-- Name: Operador unq_operador_nrolicencia; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Operador"
    ADD CONSTRAINT unq_operador_nrolicencia UNIQUE ("NroLicencia");


--
-- Name: Usuario unq_usuario_alias; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Usuario"
    ADD CONSTRAINT unq_usuario_alias UNIQUE ("Alias");


--
-- Name: TimerItemServicio unq_itemservicio_idreserva_0; Type: CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerItemServicio"
    ADD CONSTRAINT unq_itemservicio_idreserva_0 UNIQUE ("IdTimerReserva");


--
-- Name: IX_ConfiguracionHorario_Dia_Estado; Type: INDEX; Schema: public
--

CREATE INDEX "IX_ConfiguracionHorario_Dia_Estado" ON public."ConfiguracionHorario" USING btree ("NroDia", "Estado") INCLUDE ("HoraInicio", "HoraFinal");


--
-- Name: IX_Excepcion_Fecha_Estado; Type: INDEX; Schema: public
--

CREATE INDEX "IX_Excepcion_Fecha_Estado" ON public."Excepcion" USING btree ("Fecha", "Estado") INCLUDE ("TiempoInicio", "TiempoFinal");


--
-- Name: IX_Unidad_Estado_Operacion_Capacidad; Type: INDEX; Schema: public
--

CREATE INDEX "IX_Unidad_Estado_Operacion_Capacidad" ON public."Unidad" USING btree ("Estado", "EstadoOperacion", "Capacidad");


--
-- Name: IX_Reserva_Fecha_Capacidad_Estado; Type: INDEX; Schema: public
--

CREATE INDEX "IX_Reserva_Fecha_Capacidad_Estado" ON public."Reserva" USING btree ("FechaServicio", "CapacidadRequerida", "EstadoOperacion") INCLUDE ("HoraInicio", "HoraFin");


--
-- Name: IX_TimerReserva_Fecha_Capacidad; Type: INDEX; Schema: public
--

CREATE INDEX "IX_TimerReserva_Fecha_Capacidad" ON public."TimerReserva" USING btree ("FechaServicio", "CapacidadRequerida") INCLUDE ("HoraInicio", "HoraFin", "TimerExpiracion", "FechaCreacion");


--
-- Name: TimerItemServicio FK_TimerItemServicio_TimerReserva; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerItemServicio"
    ADD CONSTRAINT "FK_TimerItemServicio_TimerReserva" FOREIGN KEY ("IdTimerReserva") REFERENCES public."TimerReserva"("Id") ON DELETE CASCADE;


--
-- Name: BitacoraMantenimiento fk_bitacoramantenimiento_unidad; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."BitacoraMantenimiento"
    ADD CONSTRAINT fk_bitacoramantenimiento_unidad FOREIGN KEY ("IdUnidad") REFERENCES public."Unidad"("Id");


--
-- Name: Cliente fk_cliente_usuario; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Cliente"
    ADD CONSTRAINT fk_cliente_usuario FOREIGN KEY ("IdUsuario") REFERENCES public."Usuario"("Id");


--
-- Name: Disponibilidad fk_disponibilidad_operador; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Disponibilidad"
    ADD CONSTRAINT fk_disponibilidad_operador FOREIGN KEY ("IdOperador") REFERENCES public."Operador"("Id");


--
-- Name: Operador fk_operador_usuario; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Operador"
    ADD CONSTRAINT fk_operador_usuario FOREIGN KEY ("IdUsuario") REFERENCES public."Usuario"("Id");


--
-- Name: Reserva fk_reserva_cliente; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Reserva"
    ADD CONSTRAINT fk_reserva_cliente FOREIGN KEY ("IdCliente") REFERENCES public."Cliente"("Id");


--
-- Name: TimerReserva fk_reserva_cliente_0; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerReserva"
    ADD CONSTRAINT fk_reserva_cliente_0 FOREIGN KEY ("IdCliente") REFERENCES public."Cliente"("Id");


--
-- Name: Reserva fk_reserva_unidad; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Reserva"
    ADD CONSTRAINT fk_reserva_unidad FOREIGN KEY ("IdUnidad") REFERENCES public."Unidad"("Id");


--
-- Name: TimerReserva fk_reserva_unidad_0; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerReserva"
    ADD CONSTRAINT fk_reserva_unidad_0 FOREIGN KEY ("IdUnidad") REFERENCES public."Unidad"("Id");


--
-- Name: Reserva fk_reserva_operador; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."Reserva"
    ADD CONSTRAINT fk_reserva_operador FOREIGN KEY ("IdOperador") REFERENCES public."Operador"("Id");


--
-- Name: TimerReserva fk_reserva_operador_0; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerReserva"
    ADD CONSTRAINT fk_reserva_operador_0 FOREIGN KEY ("IdOperador") REFERENCES public."Operador"("Id");


--
-- Name: TimerItemServicio fk_itemservicio_0_timerreserva; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."TimerItemServicio"
    ADD CONSTRAINT fk_itemservicio_0_timerreserva FOREIGN KEY ("IdTimerReserva") REFERENCES public."TimerReserva"("Id");


--
-- Name: ItemServicio fk_itemservicio_reserva; Type: FK CONSTRAINT; Schema: public
--

ALTER TABLE ONLY public."ItemServicio"
    ADD CONSTRAINT fk_itemservicio_reserva FOREIGN KEY ("IdReserva") REFERENCES public."Reserva"("Id");


--
-- PostgreSQL database dump complete
--


-- =====================================================================
-- EXTENSIONES FLOTIQ: personalización por empresa y tipos de unidad
-- =====================================================================

--
-- Catálogo de tipos de unidad (grúa plataforma, camión minero, limusina…).
-- "UnidadCapacidad" es la etiqueta de la capacidad ("vehículos", "toneladas",
-- "pasajeros"…). "EsquemaAtributos" define campos personalizados que se
-- guardan en "Unidad"."Atributos":
--   [{"clave":"horometro","etiqueta":"Horómetro","tipo":"number","requerido":false}]
--

CREATE TABLE public."TipoUnidad" (
    "Id" integer GENERATED ALWAYS AS IDENTITY,
    "Nombre" character varying(60) NOT NULL,
    "Descripcion" character varying(200),
    "Icono" character varying(40) DEFAULT 'truck'::character varying NOT NULL,
    "UnidadCapacidad" character varying(30) DEFAULT 'unidades'::character varying NOT NULL,
    "CapacidadMaxima" smallint DEFAULT 10 NOT NULL,
    "EsquemaAtributos" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT pk_tipounidad PRIMARY KEY ("Id"),
    CONSTRAINT ck_tipounidad_estado CHECK ((("Estado")::text = ANY (ARRAY['ACTIVO'::text, 'INACTIVO'::text]))),
    CONSTRAINT ck_tipounidad_capacidad CHECK ("CapacidadMaxima" >= 1)
);

CREATE UNIQUE INDEX "UX_TipoUnidad_Nombre_Activo" ON public."TipoUnidad" (lower("Nombre")) WHERE "Estado" = 'ACTIVO';

ALTER TABLE ONLY public."Unidad"
    ADD CONSTRAINT fk_unidad_tipounidad FOREIGN KEY ("IdTipoUnidad") REFERENCES public."TipoUnidad"("Id");
ALTER TABLE ONLY public."Reserva"
    ADD CONSTRAINT fk_reserva_tipounidad FOREIGN KEY ("IdTipoUnidad") REFERENCES public."TipoUnidad"("Id");
ALTER TABLE ONLY public."TimerReserva"
    ADD CONSTRAINT fk_timerreserva_tipounidad FOREIGN KEY ("IdTipoUnidad") REFERENCES public."TipoUnidad"("Id");

CREATE INDEX "IX_Unidad_Tipo_Estado" ON public."Unidad" USING btree ("IdTipoUnidad", "Estado", "EstadoOperacion", "Capacidad");
CREATE INDEX "IX_Reserva_Fecha_Tipo" ON public."Reserva" USING btree ("FechaServicio", "IdTipoUnidad", "EstadoOperacion") INCLUDE ("HoraInicio", "HoraFin", "CapacidadRequerida");


--
-- Configuración de la empresa (una sola fila por instalación).
-- Controla marca, terminología, módulos activos, moneda y regla de cobro.
--

CREATE TABLE public."ConfiguracionEmpresa" (
    "Id" integer GENERATED ALWAYS AS IDENTITY,
    "Vertical" character varying(20) DEFAULT 'GENERICO'::character varying NOT NULL,
    "NombreComercial" character varying(100) DEFAULT 'FLOTIQ'::character varying NOT NULL,
    "RazonSocial" character varying(150),
    "IdentificacionFiscal" character varying(20),
    "Eslogan" character varying(150),
    "LogoUrl" text,
    "ColorPrimario" character varying(9) DEFAULT '#0B5FFF'::character varying NOT NULL,
    "ColorSecundario" character varying(9) DEFAULT '#0F172A'::character varying NOT NULL,
    "ColorAcento" character varying(9) DEFAULT '#14B8A6'::character varying NOT NULL,
    "ColorTextoPrimario" character varying(9),
    "ColorTextoSecundario" character varying(9),
    "Moneda" character varying(3) DEFAULT 'USD'::character varying NOT NULL,
    "SimboloMoneda" character varying(5) DEFAULT '$'::character varying NOT NULL,
    "Locale" character varying(10) DEFAULT 'es-PE'::character varying NOT NULL,
    "PaisMapa" character varying(2) DEFAULT 'pe'::character varying NOT NULL,
    "CobroPorCapacidad" boolean DEFAULT true NOT NULL,
    "Terminologia" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "Modulos" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "TiposItem" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "Estado" character varying(10) DEFAULT 'ACTIVO'::character varying NOT NULL,
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "FechaActualizacion" timestamp(6) without time zone,
    "CreadoPor" integer NOT NULL,
    "ActualizadoPor" integer,
    CONSTRAINT pk_configuracionempresa PRIMARY KEY ("Id"),
    CONSTRAINT ck_configuracionempresa_vertical CHECK ((("Vertical")::text = ANY (ARRAY['GENERICO'::text, 'GRUAS'::text, 'MINERIA'::text, 'LIMUSINAS'::text, 'CARGA'::text, 'MAQUINARIA'::text]))),
    CONSTRAINT ck_configuracionempresa_estado CHECK ((("Estado")::text = ANY (ARRAY['ACTIVO'::text, 'INACTIVO'::text])))
);

COMMENT ON COLUMN public."ConfiguracionEmpresa"."Terminologia" IS
'Etiquetas visibles: unidad, unidades, operador, operadores, cliente, clientes, servicio, servicios, item, items, identificadorItem, codigoUnidad, documentoUnidad, mantenimiento, lecturaMantenimiento, capacidad, origen, destino';
COMMENT ON COLUMN public."ConfiguracionEmpresa"."Modulos" IS
'Interruptores: reservaCliente, itemsServicio, mantenimiento, cobranzas, geocerca, tarifaPorKm, destinoRequerido';
COMMENT ON COLUMN public."ConfiguracionEmpresa"."ColorTextoPrimario" IS
'Color del texto sobre el color primario (botones, menú activo). NULL = automático (blanco o negro según contraste)';
COMMENT ON COLUMN public."ConfiguracionEmpresa"."ColorTextoSecundario" IS
'Color del texto sobre el color secundario (barra lateral). NULL = automático';
COMMENT ON COLUMN public."ConfiguracionEmpresa"."TiposItem" IS
'Opciones del tipo de ítem del servicio, p. ej. ["Sedán","SUV","Camioneta"] o ["Pasajero"]';


--
-- Factor de cobro: si la empresa cobra por capacidad (ej. por vehículo
-- remolcado) el costo se multiplica por la capacidad requerida.
--

CREATE FUNCTION public.fn_factorcobro(_capacidadrequerida smallint) RETURNS integer
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE WHEN COALESCE((SELECT ce."CobroPorCapacidad" FROM public."ConfiguracionEmpresa" ce
                               WHERE ce."Estado" = 'ACTIVO' LIMIT 1), true)
                THEN _capacidadrequerida::integer ELSE 1 END;
$$;


CREATE FUNCTION public.fn_configuracionempresa() RETURNS TABLE("Id" integer, "Vertical" character varying, "NombreComercial" character varying, "RazonSocial" character varying, "IdentificacionFiscal" character varying, "Eslogan" character varying, "LogoUrl" text, "ColorPrimario" character varying, "ColorSecundario" character varying, "ColorAcento" character varying, "ColorTextoPrimario" character varying, "ColorTextoSecundario" character varying, "Moneda" character varying, "SimboloMoneda" character varying, "Locale" character varying, "PaisMapa" character varying, "CobroPorCapacidad" boolean, "Terminologia" jsonb, "Modulos" jsonb, "TiposItem" jsonb)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT ce."Id", ce."Vertical", ce."NombreComercial", ce."RazonSocial", ce."IdentificacionFiscal",
           ce."Eslogan", ce."LogoUrl", ce."ColorPrimario", ce."ColorSecundario", ce."ColorAcento",
           ce."ColorTextoPrimario", ce."ColorTextoSecundario",
           ce."Moneda", ce."SimboloMoneda", ce."Locale", ce."PaisMapa", ce."CobroPorCapacidad",
           ce."Terminologia", ce."Modulos", ce."TiposItem"
    FROM   "ConfiguracionEmpresa" ce
    WHERE  ce."Estado" = 'ACTIVO'
    ORDER BY ce."Id"
    LIMIT 1;
END;
$$;


CREATE PROCEDURE public.sp_updconfiguracionempresa(IN _id integer, IN _vertical character varying, IN _nombrecomercial character varying, IN _razonsocial character varying, IN _identificacionfiscal character varying, IN _eslogan character varying, IN _logourl text, IN _colorprimario character varying, IN _colorsecundario character varying, IN _coloracento character varying, IN _colortextoprimario character varying, IN _colortextosecundario character varying, IN _moneda character varying, IN _simbolomoneda character varying, IN _locale character varying, IN _paismapa character varying, IN _cobroporcapacidad boolean, IN _terminologia jsonb, IN _modulos jsonb, IN _tiposItem jsonb, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    IF COALESCE(TRIM(_NombreComercial), '') = '' THEN
        _Mensaje := 'El nombre comercial es obligatorio.';
        RETURN;
    END IF;

    IF _ColorPrimario !~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'
       OR _ColorSecundario !~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'
       OR _ColorAcento !~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'
       OR COALESCE(NULLIF(TRIM(_ColorTextoPrimario), ''), '#000000') !~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'
       OR COALESCE(NULLIF(TRIM(_ColorTextoSecundario), ''), '#000000') !~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$' THEN
        _Mensaje := 'Los colores deben tener formato hexadecimal (#RRGGBB).';
        RETURN;
    END IF;

    IF _Moneda !~ '^[A-Za-z]{3}$' THEN
        _Mensaje := 'La moneda debe ser un código ISO 4217 de 3 letras (ej. PEN, USD).';
        RETURN;
    END IF;

    UPDATE "ConfiguracionEmpresa"
    SET    "Vertical"             = _Vertical,
           "NombreComercial"      = TRIM(_NombreComercial),
           "RazonSocial"          = NULLIF(TRIM(_RazonSocial), ''),
           "IdentificacionFiscal" = NULLIF(TRIM(_IdentificacionFiscal), ''),
           "Eslogan"              = NULLIF(TRIM(_Eslogan), ''),
           "LogoUrl"              = NULLIF(TRIM(_LogoUrl), ''),
           "ColorPrimario"        = _ColorPrimario,
           "ColorSecundario"      = _ColorSecundario,
           "ColorAcento"          = _ColorAcento,
           "ColorTextoPrimario"   = NULLIF(TRIM(_ColorTextoPrimario), ''),
           "ColorTextoSecundario" = NULLIF(TRIM(_ColorTextoSecundario), ''),
           "Moneda"               = UPPER(_Moneda),
           "SimboloMoneda"        = _SimboloMoneda,
           "Locale"               = _Locale,
           "PaisMapa"             = LOWER(_PaisMapa),
           "CobroPorCapacidad"    = _CobroPorCapacidad,
           "Terminologia"         = COALESCE(_Terminologia, '{}'::jsonb),
           "Modulos"              = COALESCE(_Modulos, '{}'::jsonb),
           "TiposItem"            = COALESCE(_TiposItem, '[]'::jsonb),
           "FechaActualizacion"   = NOW(),
           "ActualizadoPor"       = _ActualizadoPor
    WHERE  "Id" = _Id;

    IF NOT FOUND THEN
        _Mensaje := 'No se encontró la configuración de la empresa.';
        RETURN;
    END IF;

    _Exitoso := 1;
    _Mensaje := 'Configuración de la empresa actualizada correctamente.';
END;
$$;


CREATE FUNCTION public.fn_listtiposunidad(_estado character varying DEFAULT NULL::character varying) RETURNS TABLE("Id" integer, "Nombre" character varying, "Descripcion" character varying, "Icono" character varying, "UnidadCapacidad" character varying, "CapacidadMaxima" smallint, "EsquemaAtributos" jsonb, "Estado" character varying, "TotalUnidades" integer, "UnidadesOperativas" integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT tu."Id", tu."Nombre", tu."Descripcion", tu."Icono", tu."UnidadCapacidad",
           tu."CapacidadMaxima", tu."EsquemaAtributos", tu."Estado",
           (SELECT COUNT(*)::INT FROM "Unidad" u WHERE u."IdTipoUnidad" = tu."Id" AND u."Estado" = 'ACTIVO'),
           (SELECT COUNT(*)::INT FROM "Unidad" u WHERE u."IdTipoUnidad" = tu."Id" AND u."Estado" = 'ACTIVO'
                                                  AND u."EstadoOperacion" = 'OPERATIVA')
    FROM   "TipoUnidad" tu
    WHERE  (_Estado IS NULL OR tu."Estado" = _Estado)
    ORDER BY tu."Nombre";
END;
$$;


CREATE PROCEDURE public.sp_creupdtipounidad(IN _id integer, IN _nombre character varying, IN _descripcion character varying, IN _icono character varying, IN _unidadcapacidad character varying, IN _capacidadmaxima smallint, IN _esquemaatributos jsonb, IN _usuarioid integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text, INOUT _idnuevo integer DEFAULT 0)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    IF EXISTS (
        SELECT 1 FROM "TipoUnidad"
        WHERE  lower("Nombre") = lower(TRIM(_Nombre))
          AND  "Estado" = 'ACTIVO'
          AND  "Id" <> COALESCE(_Id, 0)
    ) THEN
        _Mensaje := 'Ya existe un tipo de unidad activo con el nombre "' || TRIM(_Nombre) || '".';
        RETURN;
    END IF;

    IF _Id = 0 THEN
        INSERT INTO "TipoUnidad" ("Nombre", "Descripcion", "Icono", "UnidadCapacidad",
                                  "CapacidadMaxima", "EsquemaAtributos", "CreadoPor")
        VALUES (TRIM(_Nombre), NULLIF(TRIM(_Descripcion), ''), COALESCE(NULLIF(TRIM(_Icono), ''), 'truck'),
                TRIM(_UnidadCapacidad), _CapacidadMaxima, COALESCE(_EsquemaAtributos, '[]'::jsonb), _UsuarioId)
        RETURNING "Id" INTO _IdNuevo;

        _Exitoso := 1;
        _Mensaje := 'Tipo de unidad creado correctamente.';
    ELSE
        UPDATE "TipoUnidad"
        SET    "Nombre"             = TRIM(_Nombre),
               "Descripcion"        = NULLIF(TRIM(_Descripcion), ''),
               "Icono"              = COALESCE(NULLIF(TRIM(_Icono), ''), 'truck'),
               "UnidadCapacidad"    = TRIM(_UnidadCapacidad),
               "CapacidadMaxima"    = _CapacidadMaxima,
               "EsquemaAtributos"   = COALESCE(_EsquemaAtributos, '[]'::jsonb),
               "FechaActualizacion" = NOW(),
               "ActualizadoPor"     = _UsuarioId
        WHERE  "Id" = _Id;

        IF NOT FOUND THEN
            _Mensaje := 'El tipo de unidad no existe.';
            RETURN;
        END IF;

        _Exitoso := 1;
        _Mensaje := 'Tipo de unidad actualizado correctamente.';
        _IdNuevo := _Id;
    END IF;
END;
$$;


CREATE PROCEDURE public.sp_updestadotipounidad(IN _id integer, IN _nuevoestado character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    _Exitoso := 0;
    _Mensaje := '';

    IF NOT EXISTS (SELECT 1 FROM "TipoUnidad" WHERE "Id" = _Id) THEN
        _Mensaje := 'El tipo de unidad no existe.';
        RETURN;
    END IF;

    IF _NuevoEstado = 'INACTIVO' AND EXISTS (
        SELECT 1 FROM "Unidad" WHERE "IdTipoUnidad" = _Id AND "Estado" = 'ACTIVO'
    ) THEN
        _Mensaje := 'No se puede desactivar: existen unidades activas de este tipo.';
        RETURN;
    END IF;

    UPDATE "TipoUnidad"
    SET    "Estado"             = _NuevoEstado,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _ActualizadoPor
    WHERE  "Id" = _Id;

    _Exitoso := 1;
    _Mensaje := CASE _NuevoEstado WHEN 'INACTIVO' THEN 'Tipo de unidad desactivado correctamente.'
                                  ELSE 'Tipo de unidad reactivado correctamente.' END;
END;
$$;


--
-- Historial de activaciones / desactivaciones de clientes y operadores.
-- Lo registran sp_updestadocliente y sp_updestadooperador (motivo opcional).
--

CREATE TABLE public."HistorialEstado" (
    "Id" integer GENERATED ALWAYS AS IDENTITY,
    "Entidad" character varying(20) NOT NULL,
    "IdEntidad" integer NOT NULL,
    "Estado" character varying(10) NOT NULL,
    "Motivo" character varying(250),
    "FechaCreacion" timestamp(6) without time zone DEFAULT now() NOT NULL,
    "CreadoPor" integer NOT NULL,
    CONSTRAINT pk_historialestado PRIMARY KEY ("Id"),
    CONSTRAINT ck_historialestado_entidad CHECK ((("Entidad")::text = ANY (ARRAY['CLIENTE'::text, 'OPERADOR'::text]))),
    CONSTRAINT ck_historialestado_estado CHECK ((("Estado")::text = ANY (ARRAY['ACTIVO'::text, 'INACTIVO'::text])))
);

CREATE INDEX "IX_HistorialEstado_Entidad" ON public."HistorialEstado" USING btree ("Entidad", "IdEntidad", "FechaCreacion");


--
-- Historial de estados de un cliente u operador, del más reciente al más
-- antiguo. Incluye como último registro el alta en el sistema.
--

CREATE FUNCTION public.fn_listhistorialestado(_entidad character varying, _identidad integer) RETURNS TABLE("Id" integer, "Estado" character varying, "Motivo" character varying, "Fecha" timestamp without time zone, "Usuario" text, "EsRegistro" boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT h."Id", h."Estado", h."Motivo", h."FechaCreacion",
           COALESCE(u."Nombres" || ' ' || u."Apellidos", 'Sistema'), false
    FROM   "HistorialEstado" h
    LEFT JOIN "Usuario" u ON u."Id" = h."CreadoPor"
    WHERE  h."Entidad" = UPPER(_Entidad) AND h."IdEntidad" = _IdEntidad
    UNION ALL
    SELECT 0, 'ACTIVO'::character varying, 'Registro en el sistema'::character varying, x."FechaCreacion",
           COALESCE(u."Nombres" || ' ' || u."Apellidos", 'Sistema'), true
    FROM  (SELECT c."FechaCreacion", c."CreadoPor" FROM "Cliente" c
           WHERE UPPER(_Entidad) = 'CLIENTE' AND c."Id" = _IdEntidad
           UNION ALL
           SELECT o."FechaCreacion", o."CreadorPor" FROM "Operador" o
           WHERE UPPER(_Entidad) = 'OPERADOR' AND o."Id" = _IdEntidad) x
    LEFT JOIN "Usuario" u ON u."Id" = x."CreadoPor"
    ORDER BY 4 DESC, 1 DESC;
END;
$$;


-- =====================================================================
-- Cobranza simplificada: Pagado / No pagado (cliente o administrador)
-- =====================================================================

--
-- Marca un servicio como pagado o no pagado. Se puede pagar por adelantado
-- (reservado, asignado o en curso) o al finalizar; no si está cancelado.
--   _IdCliente: el cliente autenticado (NULL si lo hace el administrador).
--   Un cliente solo puede marcar como pagados sus propios servicios; solo el
--   administrador puede volver a "No pagado" (p. ej. devolución de un
--   servicio pagado y luego cancelado).
--
CREATE PROCEDURE public.sp_registrarpago(IN _idreserva integer, IN _pagado boolean, IN _referencia character varying, IN _idcliente integer, IN _usuarioid integer, IN _rol character varying, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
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

--
-- Datos del pago de un servicio (para el detalle del cliente y del administrador).
--
CREATE FUNCTION public.fn_pagoreserva(_idreserva integer, _idcliente integer DEFAULT NULL::integer) RETURNS TABLE("IdReserva" integer, "EstadoOperacion" character varying, "Pagado" boolean, "FechaPago" timestamp without time zone, "ReferenciaPago" character varying, "PagoRegistradoPor" text, "RolPago" character varying, "EstadoDevolucion" character varying, "MotivoDevolucion" character varying, "FechaSolicitudDevolucion" timestamp without time zone, "ObservacionDevolucion" character varying, "FechaResolucionDevolucion" timestamp without time zone, "PuedeSolicitarDevolucion" boolean)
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


--
-- Cambio de contraseña por el propio usuario (recibe los hashes ya calculados por la API).
--

CREATE PROCEDURE public.sp_cambiarcontrasena(IN _idusuario integer, IN _contrasenaactual character varying, IN _contrasenanueva character varying, INOUT _exitoso integer, INOUT _mensaje text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    _Estado     character varying(20);
    _Contrasena character varying(100);
BEGIN
    _Exitoso := 0;
    _Mensaje  := '';

    SELECT "Estado", "Contrasena"
    INTO   _Estado, _Contrasena
    FROM   "Usuario"
    WHERE  "Id" = _IdUsuario;

    IF NOT FOUND THEN
        _Mensaje := 'El usuario no existe.';
        RETURN;
    END IF;

    IF _Estado <> 'ACTIVO' THEN
        _Mensaje := 'El usuario se encuentra inactivo.';
        RETURN;
    END IF;

    IF COALESCE(_ContrasenaActual, '') = '' OR COALESCE(_ContrasenaNueva, '') = '' THEN
        _Mensaje := 'Debe indicar la contraseña actual y la nueva.';
        RETURN;
    END IF;

    IF _Contrasena <> _ContrasenaActual THEN
        _Mensaje := 'La contraseña actual es incorrecta.';
        RETURN;
    END IF;

    IF _ContrasenaNueva = _Contrasena THEN
        _Mensaje := 'La nueva contraseña debe ser diferente de la actual.';
        RETURN;
    END IF;

    UPDATE "Usuario"
    SET    "Contrasena"         = _ContrasenaNueva,
           "FechaActualizacion" = NOW(),
           "ActualizadoPor"     = _IdUsuario
    WHERE  "Id" = _IdUsuario;

    COMMIT;
    _Exitoso := 1;
    _Mensaje  := 'Contraseña actualizada correctamente.';
END;
$$;

-- =====================================================================
-- Devoluciones: el cliente las solicita, el administrador las resuelve
-- =====================================================================

--
-- Un servicio pagado admite solicitud de devolución si fue cancelado, o si
-- su fecha ya pasó sin que se finalizara. No si ya hay una solicitud
-- pendiente o aprobada (sí tras un rechazo).
--
CREATE FUNCTION public.fn_puedesolicitardevolucion(_idreserva integer) RETURNS boolean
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

CREATE PROCEDURE public.sp_solicitardevolucion(IN _idreserva integer, IN _idcliente integer, IN _motivo character varying, IN _usuarioid integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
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

--
-- Aprobar: el dinero se da por devuelto (estado de pago DEVUELTO no existe;
-- queda "no pagado" con EstadoDevolucion = APROBADA) y el servicio se cancela
-- si aún no lo estaba, liberando unidad y operador.
--
CREATE PROCEDURE public.sp_resolverdevolucion(IN _idreserva integer, IN _aprobar boolean, IN _observacion character varying, IN _usuarioid integer, INOUT _exitoso integer DEFAULT 0, INOUT _mensaje text DEFAULT ''::text)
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
