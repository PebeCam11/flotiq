-- =====================================================================
-- FLOTIQ — Migración 001
--   1. Historial de activaciones/desactivaciones de clientes y operadores
--      (tabla "HistorialEstado", motivo opcional en sp_updestadocliente y
--      sp_updestadooperador, función fn_listhistorialestado).
--   2. Colores de texto sobre el color primario y el secundario
--      ("ColorTextoPrimario", "ColorTextoSecundario"; NULL = automático).
--
-- Solo para bases creadas ANTES de esta migración (01_schema.sql ya la
-- incluye). Es idempotente: puede ejecutarse más de una vez.
--   psql -U postgres -d flotiq -v ON_ERROR_STOP=1 -f migraciones/001_historial_estado_y_colores_texto.sql
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

-- ---------------------------------------------------------------------
-- 1. Historial de estados
-- ---------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public."HistorialEstado" (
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

CREATE INDEX IF NOT EXISTS "IX_HistorialEstado_Entidad" ON public."HistorialEstado" USING btree ("Entidad", "IdEntidad", "FechaCreacion");

DROP PROCEDURE IF EXISTS public.sp_updestadocliente(integer, character varying, integer, integer, text);
DROP PROCEDURE IF EXISTS public.sp_updestadooperador(integer, character varying, integer, integer, text);

CREATE OR REPLACE PROCEDURE public.sp_updestadocliente(IN _idcliente integer, IN _nuevoestado character varying, IN _motivo character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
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

CREATE OR REPLACE PROCEDURE public.sp_updestadooperador(IN _idoperador integer, IN _nuevoestado character varying, IN _motivo character varying, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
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
-- Historial de estados de un cliente u operador, del más reciente al más
-- antiguo. Incluye como último registro el alta en el sistema.
--
CREATE OR REPLACE FUNCTION public.fn_listhistorialestado(_entidad character varying, _identidad integer) RETURNS TABLE("Id" integer, "Estado" character varying, "Motivo" character varying, "Fecha" timestamp without time zone, "Usuario" text, "EsRegistro" boolean)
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


-- ---------------------------------------------------------------------
-- 2. Colores de texto (NULL = automático según el contraste del fondo)
-- ---------------------------------------------------------------------

ALTER TABLE public."ConfiguracionEmpresa" ADD COLUMN IF NOT EXISTS "ColorTextoPrimario" character varying(9);
ALTER TABLE public."ConfiguracionEmpresa" ADD COLUMN IF NOT EXISTS "ColorTextoSecundario" character varying(9);

DROP FUNCTION IF EXISTS public.fn_configuracionempresa();
DROP PROCEDURE IF EXISTS public.sp_updconfiguracionempresa(integer, character varying, character varying, character varying, character varying, character varying, text, character varying, character varying, character varying, character varying, character varying, character varying, character varying, boolean, jsonb, jsonb, jsonb, integer, integer, text);

CREATE OR REPLACE FUNCTION public.fn_configuracionempresa() RETURNS TABLE("Id" integer, "Vertical" character varying, "NombreComercial" character varying, "RazonSocial" character varying, "IdentificacionFiscal" character varying, "Eslogan" character varying, "LogoUrl" text, "ColorPrimario" character varying, "ColorSecundario" character varying, "ColorAcento" character varying, "ColorTextoPrimario" character varying, "ColorTextoSecundario" character varying, "Moneda" character varying, "SimboloMoneda" character varying, "Locale" character varying, "PaisMapa" character varying, "CobroPorCapacidad" boolean, "Terminologia" jsonb, "Modulos" jsonb, "TiposItem" jsonb)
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

CREATE OR REPLACE PROCEDURE public.sp_updconfiguracionempresa(IN _id integer, IN _vertical character varying, IN _nombrecomercial character varying, IN _razonsocial character varying, IN _identificacionfiscal character varying, IN _eslogan character varying, IN _logourl text, IN _colorprimario character varying, IN _colorsecundario character varying, IN _coloracento character varying, IN _colortextoprimario character varying, IN _colortextosecundario character varying, IN _moneda character varying, IN _simbolomoneda character varying, IN _locale character varying, IN _paismapa character varying, IN _cobroporcapacidad boolean, IN _terminologia jsonb, IN _modulos jsonb, IN _tiposItem jsonb, IN _actualizadopor integer, INOUT _exitoso integer, INOUT _mensaje text)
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

COMMIT;
