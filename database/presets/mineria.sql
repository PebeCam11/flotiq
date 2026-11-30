-- =====================================================================
-- FLOTIQ — Preset MINERÍA (equipos y vehículos de mina)
-- Órdenes de trabajo para camiones, cisternas y buses de personal.
-- La capacidad se expresa por tipo (toneladas, m³, pasajeros) y el
-- costo NO se multiplica por la capacidad.
-- Ejecutar una sola vez después de 02_seed_base.sql.
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

UPDATE public."ConfiguracionEmpresa"
SET "Vertical"          = 'MINERIA',
    "NombreComercial"   = 'FLOTIQ Minería',
    "Eslogan"           = 'Despacho de equipos de mina sin fricción',
    "ColorPrimario"     = '#D97706',
    "ColorSecundario"   = '#1C1917',
    "ColorAcento"       = '#FACC15',
    "CobroPorCapacidad" = false,
    "Terminologia" = '{
      "unidad": "Equipo", "unidades": "Equipos",
      "operador": "Operador de equipo", "operadores": "Operadores de equipo",
      "cliente": "Área / Contrata", "clientes": "Áreas / Contratas",
      "servicio": "Orden de trabajo", "servicios": "Órdenes de trabajo",
      "item": "Carga", "items": "Cargas", "identificadorItem": "Lote / Guía",
      "codigoUnidad": "Código interno", "documentoUnidad": "Certificación de operación",
      "mantenimiento": "Mantenimiento", "lecturaMantenimiento": "Horómetro",
      "capacidad": "Capacidad requerida", "origen": "Punto de carguío", "destino": "Punto de descarga",
      "licencia": "Autorización de manejo (fotocheck)"
    }'::jsonb,
    "Modulos" = '{
      "reservaCliente": true, "itemsServicio": true, "mantenimiento": true,
      "cobranzas": false, "geocerca": true, "tarifaPorKm": true, "destinoRequerido": true
    }'::jsonb,
    "TiposItem"          = '["Mineral", "Desmonte", "Agua", "Insumos", "Personal"]'::jsonb,
    "FechaActualizacion" = NOW(),
    "ActualizadoPor"     = 1;

UPDATE public."TipoUnidad"
SET "Estado" = 'INACTIVO', "FechaActualizacion" = NOW(), "ActualizadoPor" = 1
WHERE "Nombre" = 'Unidad estándar'
  AND NOT EXISTS (SELECT 1 FROM public."Unidad" u WHERE u."IdTipoUnidad" = "TipoUnidad"."Id");

INSERT INTO public."TipoUnidad" ("Nombre", "Descripcion", "Icono", "UnidadCapacidad", "CapacidadMaxima", "EsquemaAtributos", "CreadoPor")
VALUES
 ('Camión minero', 'Acarreo de mineral y desmonte', 'truck', 'toneladas', 300,
  '[{"clave":"horometro","etiqueta":"Horómetro actual","tipo":"number","requerido":true},
    {"clave":"nroInterno","etiqueta":"N.º interno","tipo":"text","requerido":true}]'::jsonb, 1),
 ('Cisterna de agua', 'Riego de vías y abastecimiento', 'droplets', 'm³', 40,
  '[{"clave":"horometro","etiqueta":"Horómetro actual","tipo":"number","requerido":true}]'::jsonb, 1),
 ('Bus de personal', 'Traslado de turnos', 'bus', 'pasajeros', 45,
  '[{"clave":"cinturones","etiqueta":"Cinturones de 3 puntos","tipo":"boolean","requerido":false}]'::jsonb, 1);

-- En mina se opera 24/7
UPDATE public."ConfiguracionHorario"
SET "HoraInicio" = TIME '00:00', "HoraFinal" = TIME '23:00', "Estado" = 'ACTIVO', "FechaActualizacion" = NOW(), "ActualizadoPor" = 1;

COMMIT;
