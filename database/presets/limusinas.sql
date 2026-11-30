-- =====================================================================
-- FLOTIQ — Preset LIMUSINAS (transporte ejecutivo y eventos)
-- Se reservan vehículos por número de pasajeros; el costo NO se
-- multiplica por pasajero.
-- Ejecutar una sola vez después de 02_seed_base.sql.
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

UPDATE public."ConfiguracionEmpresa"
SET "Vertical"          = 'LIMUSINAS',
    "NombreComercial"   = 'FLOTIQ Luxury',
    "Eslogan"           = 'Traslados ejecutivos a tiempo, siempre',
    "ColorPrimario"     = '#111827',
    "ColorSecundario"   = '#030712',
    "ColorAcento"       = '#C9A227',
    "CobroPorCapacidad" = false,
    "Terminologia" = '{
      "unidad": "Vehículo", "unidades": "Vehículos",
      "operador": "Chofer", "operadores": "Choferes",
      "cliente": "Cliente", "clientes": "Clientes",
      "servicio": "Reserva", "servicios": "Reservas",
      "item": "Pasajero", "items": "Pasajeros", "identificadorItem": "Documento",
      "codigoUnidad": "Placa", "documentoUnidad": "SOAT",
      "mantenimiento": "Mantenimiento", "lecturaMantenimiento": "Kilometraje",
      "capacidad": "Pasajeros", "origen": "Recojo", "destino": "Destino",
      "licencia": "Licencia profesional"
    }'::jsonb,
    "Modulos" = '{
      "reservaCliente": true, "itemsServicio": true, "mantenimiento": true,
      "cobranzas": true, "geocerca": true, "tarifaPorKm": true, "destinoRequerido": true
    }'::jsonb,
    "TiposItem"          = '["Adulto", "Niño", "VIP"]'::jsonb,
    "FechaActualizacion" = NOW(),
    "ActualizadoPor"     = 1;

UPDATE public."TipoUnidad"
SET "Estado" = 'INACTIVO', "FechaActualizacion" = NOW(), "ActualizadoPor" = 1
WHERE "Nombre" = 'Unidad estándar'
  AND NOT EXISTS (SELECT 1 FROM public."Unidad" u WHERE u."IdTipoUnidad" = "TipoUnidad"."Id");

INSERT INTO public."TipoUnidad" ("Nombre", "Descripcion", "Icono", "UnidadCapacidad", "CapacidadMaxima", "EsquemaAtributos", "CreadoPor")
VALUES
 ('Limusina stretch', 'Bodas, eventos y galas', 'car', 'pasajeros', 10,
  '[{"clave":"color","etiqueta":"Color","tipo":"text","requerido":true},
    {"clave":"bar","etiqueta":"Minibar","tipo":"boolean","requerido":false}]'::jsonb, 1),
 ('SUV ejecutiva', 'Traslados corporativos y aeropuerto', 'car', 'pasajeros', 6,
  '[{"clave":"color","etiqueta":"Color","tipo":"text","requerido":true},
    {"clave":"wifi","etiqueta":"Wi-Fi a bordo","tipo":"boolean","requerido":false}]'::jsonb, 1),
 ('Van premium', 'Grupos y comitivas', 'bus', 'pasajeros', 12,
  '[{"clave":"wifi","etiqueta":"Wi-Fi a bordo","tipo":"boolean","requerido":false}]'::jsonb, 1);

COMMIT;
