-- =====================================================================
-- FLOTIQ — Datos base (ejecutar después de 01_schema.sql)
-- Deja la instancia lista para usarse con la vertical GENÉRICA.
-- Luego, opcionalmente, ejecute UN preset de database/presets/.
--
-- Usuario inicial:
--   correo:     admin@flotiq.app
--   contraseña: Flotiq2026!   (cámbiela tras el primer ingreso)
-- Las contraseñas se guardan como MD5 en formato GUID (ver AuthRepository).
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

-- Usuario administrador inicial (CreadoPor = 1 apunta a sí mismo)
INSERT INTO public."Usuario" ("Alias", "Contrasena", "Correo", "Nombres", "Apellidos", "Rol", "Estado", "Telefono", "CreadoPor")
OVERRIDING SYSTEM VALUE
VALUES (NULL, '335E75C1-E1D4-C57A-8D9C-2A260E5DB4E9', 'admin@flotiq.app', 'Administrador', 'FLOTIQ', 'ADMINISTRADOR', 'ACTIVO', '000000000', 1)
ON CONFLICT DO NOTHING;
SELECT setval('public."Usuario_Id_seq"', GREATEST((SELECT MAX("Id") FROM public."Usuario"), 1));

-- Configuración de la empresa (vertical genérica)
INSERT INTO public."ConfiguracionEmpresa" (
    "Vertical", "NombreComercial", "Eslogan", "ColorPrimario", "ColorSecundario", "ColorAcento",
    "Moneda", "SimboloMoneda", "Locale", "PaisMapa", "CobroPorCapacidad",
    "Terminologia", "Modulos", "TiposItem", "CreadoPor")
VALUES (
    'GENERICO', 'FLOTIQ', 'Planificación inteligente de flotas', '#0B5FFF', '#0F172A', '#14B8A6',
    'USD', '$', 'es-PE', 'pe', false,
    '{
      "unidad": "Unidad", "unidades": "Unidades",
      "operador": "Operador", "operadores": "Operadores",
      "cliente": "Cliente", "clientes": "Clientes",
      "servicio": "Servicio", "servicios": "Servicios",
      "item": "Ítem", "items": "Ítems", "identificadorItem": "Identificador",
      "codigoUnidad": "Código / Placa", "documentoUnidad": "Seguro / SOAT",
      "mantenimiento": "Mantenimiento", "lecturaMantenimiento": "Kilometraje",
      "capacidad": "Capacidad", "origen": "Origen", "destino": "Destino",
      "licencia": "Licencia"
    }'::jsonb,
    '{
      "reservaCliente": true, "itemsServicio": true, "mantenimiento": true,
      "cobranzas": true, "geocerca": true, "tarifaPorKm": true, "destinoRequerido": true
    }'::jsonb,
    '["Tipo A", "Tipo B", "Otro"]'::jsonb,
    1);

-- Tipo de unidad por defecto
INSERT INTO public."TipoUnidad" ("Nombre", "Descripcion", "Icono", "UnidadCapacidad", "CapacidadMaxima", "EsquemaAtributos", "CreadoPor")
VALUES ('Unidad estándar', 'Tipo genérico. Renómbrelo o cree sus propios tipos.', 'truck', 'unidades', 10, '[]'::jsonb, 1);

-- Parámetros operativos
INSERT INTO public."ParametroOperativo" (
    "TiempoMargenManiobra", "TiempoRetornoBase", "UmbralLargaDistancia", "TiempoTolerancia",
    "CreadoPor", "Estado", "TiempoCorte", "TimerAdministrativo", "TimerCliente", "ZonaHoraria",
    "MinutosCerca", "MinutosMedio", "CoordLatMaps", "CoordLonMaps", "MetrosCercania", "ReservaClienteOn")
VALUES (60, 60, 20.00, 30, 1, 'ACTIVO', 2, 15, 5, 'America/Lima', 15, 35, '-12.0464', '-77.0428', 500.00, true);

-- Tarifario global
INSERT INTO public."TarifarioGlobal" ("TarifaBase", "TarifaKm", "CreadoPor", "Estado")
VALUES (100.00, 5.00, 1, 'ACTIVO');

-- Horario regular (NroDia: 1 = domingo … 7 = sábado)
INSERT INTO public."ConfiguracionHorario" ("NroDia", "NombreDia", "HoraInicio", "HoraFinal", "Estado", "CreadoPor", "Rol")
SELECT d.nro, d.nombre, h.ini, h.fin, CASE WHEN d.nro = 1 THEN 'INACTIVO' ELSE 'ACTIVO' END, 1, h.rol
FROM (VALUES (1,'Domingo'),(2,'Lunes'),(3,'Martes'),(4,'Miércoles'),(5,'Jueves'),(6,'Viernes'),(7,'Sábado')) AS d(nro, nombre)
CROSS JOIN (VALUES ('CLIENTE', TIME '08:00', TIME '18:00'), ('ADMINISTRADOR', TIME '06:00', TIME '23:00')) AS h(rol, ini, fin);

COMMIT;

-- La BD trabaja en la zona horaria del negocio (debe coincidir con ParametroOperativo.ZonaHoraria)
DO $$
BEGIN
    EXECUTE format('ALTER DATABASE %I SET timezone = %L', current_database(), 'America/Lima');
END
$$;
