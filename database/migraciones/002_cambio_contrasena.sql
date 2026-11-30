-- =====================================================================
-- FLOTIQ — Migración 002
--   Cambio de contraseña por el propio usuario autenticado
--   (sp_cambiarcontrasena). Usado por PUT /api/Auth/cambiar-contrasena.
--   Recibe los valores YA hasheados por la API (PasswordHasher).
--
-- Solo para bases creadas ANTES de esta migración. Es idempotente:
-- puede ejecutarse más de una vez.
--   psql -U postgres -d flotiq -v ON_ERROR_STOP=1 -f migraciones/002_cambio_contrasena.sql
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

CREATE OR REPLACE PROCEDURE public.sp_cambiarcontrasena(IN _idusuario integer, IN _contrasenaactual character varying, IN _contrasenanueva character varying, INOUT _exitoso integer, INOUT _mensaje text)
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

COMMIT;
