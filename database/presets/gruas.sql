-- =====================================================================
-- FLOTIQ — Preset GRÚAS (auxilio y traslado de vehículos)
-- Reproduce el comportamiento de ROMO: se reservan grúas por número de
-- vehículos a trasladar y el costo se multiplica por esa cantidad.
-- Ejecutar una sola vez después de 02_seed_base.sql.
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

UPDATE public."ConfiguracionEmpresa"
SET "Vertical"          = 'GRUAS',
    "NombreComercial"   = 'FLOTIQ Grúas',
    "Eslogan"           = 'Auxilio y traslado vehicular programado',
    "ColorPrimario"     = '#155DFC',
    "ColorSecundario"   = '#0F172B',
    "ColorAcento"       = '#F97316',
    "CobroPorCapacidad" = true,
    "Terminologia" = '{
      "unidad": "Grúa", "unidades": "Grúas",
      "operador": "Operador", "operadores": "Operadores",
      "cliente": "Cliente B2B", "clientes": "Clientes B2B",
      "servicio": "Servicio", "servicios": "Servicios",
      "item": "Vehículo", "items": "Vehículos", "identificadorItem": "Placa / Patente",
      "codigoUnidad": "Placa", "documentoUnidad": "Seguro / SOAT",
      "mantenimiento": "Taller", "lecturaMantenimiento": "Kilometraje",
      "capacidad": "Vehículos por servicio", "origen": "Punto de recojo", "destino": "Punto de entrega",
      "licencia": "Licencia de conducir"
    }'::jsonb,
    "Modulos" = '{
      "reservaCliente": true, "itemsServicio": true, "mantenimiento": true,
      "cobranzas": true, "geocerca": true, "tarifaPorKm": true, "destinoRequerido": true
    }'::jsonb,
    "TiposItem"          = '["Sedán", "SUV", "Camioneta", "Pickup", "Otro"]'::jsonb,
    "FechaActualizacion" = NOW(),
    "ActualizadoPor"     = 1;

UPDATE public."TipoUnidad"
SET "Estado" = 'INACTIVO', "FechaActualizacion" = NOW(), "ActualizadoPor" = 1
WHERE "Nombre" = 'Unidad estándar'
  AND NOT EXISTS (SELECT 1 FROM public."Unidad" u WHERE u."IdTipoUnidad" = "TipoUnidad"."Id");

INSERT INTO public."TipoUnidad" ("Nombre", "Descripcion", "Icono", "UnidadCapacidad", "CapacidadMaxima", "EsquemaAtributos", "CreadoPor")
VALUES
 ('Grúa plataforma', 'Plataforma deslizable para autos y camionetas', 'truck', 'vehículos', 2,
  '[{"clave":"largoPlataforma","etiqueta":"Largo de plataforma (m)","tipo":"number","requerido":false}]'::jsonb, 1),
 ('Grúa cama baja', 'Traslado múltiple o de vehículos pesados', 'truck', 'vehículos', 6,
  '[{"clave":"pesoMaximo","etiqueta":"Peso máximo (t)","tipo":"number","requerido":true}]'::jsonb, 1);

COMMIT;
