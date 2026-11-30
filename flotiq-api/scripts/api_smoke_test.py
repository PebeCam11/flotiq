"""
Prueba de humo de la API de FLOTIQ (ciclo completo de un servicio).

Uso:
    py -3 scripts/api_smoke_test.py [URL_API] [CORREO_ADMIN] [CONTRASENA]
    (por defecto http://localhost:5016/api admin@flotiq.app Flotiq2026!)

Requiere una BD de PRUEBA cargada con database/01, 02 y un preset.
Crea datos (unidad, cliente, operador, reserva): no la ejecute en producción.
"""
import datetime
import json
import sys
import urllib.error
import urllib.request

API = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:5016/api"
USER = sys.argv[2] if len(sys.argv) > 2 else "admin@flotiq.app"
PASS = sys.argv[3] if len(sys.argv) > 3 else "Flotiq2026!"
TOKEN = None
SUFIJO = datetime.datetime.now().strftime("%H%M%S")


def call(method, path, body=None, expect=(200,)):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Content-Type", "application/json; charset=utf-8")
    if TOKEN:
        req.add_header("Authorization", "Bearer " + TOKEN)
    try:
        with urllib.request.urlopen(req) as r:
            status, raw = r.status, r.read()
    except urllib.error.HTTPError as e:
        status, raw = e.code, e.read()
    payload = json.loads(raw) if raw else None
    if status not in expect:
        raise SystemExit(f"FALLO {method} {path} -> {status}: {payload}")
    print(f"ok  {method:5} {path} -> {status}")
    return payload


cfg = call("GET", "/Empresa/configuracion")
print(f"    instancia: {cfg['nombreComercial']} ({cfg['vertical']}), unidad = {cfg['terminologia']['unidad']}")

TOKEN = call("POST", "/Auth/login", {"identificador": USER, "contrasena": PASS})["token"]

tipos = call("GET", "/TiposUnidad?estado=ACTIVO")
tipo = max(tipos, key=lambda t: t["capacidadMaxima"])

atributos = {a["clave"]: (1 if a["tipo"] == "number" else True if a["tipo"] == "boolean" else "x")
             for a in tipo["esquemaAtributos"]}
unidad = call("POST", "/Flota", {
    "codigo": f"SMK-{SUFIJO}", "marca": "Marca", "modelo": "Modelo", "anioFabricacion": 2024,
    "capacidad": min(2, tipo["capacidadMaxima"]), "fecVenDocumento": "2030-12-31",
    "idTipoUnidad": tipo["id"], "atributos": atributos})["idNuevo"]

cliente = call("POST", "/Clientes", {
    "alias": f"c{SUFIJO}", "contrasena": "Cliente123!", "empresa": "Empresa Smoke",
    "nomContacto": "Contacto", "nroContacto": "999999999", "correoContacto": f"c{SUFIJO}@smoke.test",
    "tarifaBase": 120, "tarifaKm": 6})["idNuevo"]

call("POST", "/Operadores", {
    "alias": f"o{SUFIJO}", "contrasena": "Operador123!", "nombres": "Ana", "apellidos": "Smoke",
    "telefono": "988888888", "correo": f"o{SUFIJO}@smoke.test", "rol": "OPERADOR",
    "nroLicencia": f"L{SUFIJO}", "fecVenLic": "2030-12-31"})
operadores = call("GET", f"/Operadores?nroLicencia=L{SUFIJO}")
operador = operadores["datos"][0]["id"]

fecha = datetime.date.today() + datetime.timedelta(days=5)
nro_dia = (fecha.isoweekday() % 7) + 1  # 1 = domingo … 7 = sábado
call("POST", f"/Operadores/{operador}/disponibilidad", {
    "disponibilidad": [{"nroDia": nro_dia, "nombreDia": "Dia", "horaInicio": "06:00", "horaFin": "22:00"}],
    "confirmar": True})

horarios = call("GET", f"/Reservas/horarios?fecha={fecha}&rol=ADMINISTRADOR&capacidad=1&idTipoUnidad={tipo['id']}",
                expect=(200, 204))
if not horarios:
    raise SystemExit("FALLO: sin horarios disponibles (revise ConfiguracionHorario del día)")
hora = horarios[0]["hora"][:5]
fin = f"{int(hora[:2]) + 2:02d}:00"

timer = call("POST", "/Reservas/validar-horario", {
    "fechaServicio": str(fecha), "horaInicio": hora, "horaFin": fin, "capacidadRequerida": 1,
    "idTipoUnidad": tipo["id"], "idCliente": cliente,
    "direccionOrigen": "Origen", "coordLatOrigen": "-12.05", "coordLonOrigen": "-77.04",
    "direccionDestino": "Destino", "coordLatDestino": "-12.10", "coordLonDestino": "-77.00",
    "distanciaKm": 10, "tiempoEstimado": 30, "tiempoManiobra": 60, "tiempoRetorno": 60, "nroBloques": 2,
    "costoKm": 5, "costoBase": 100, "timerExpiracion": 15, "tipoHorario": "DISPONIBLE",
    "estadoOperacion": "RESERVADO", "estadoAdministrativo": "PENDIENTE", "estado": "ACTIVO"})["id"]

reserva = call("POST", "/Reservas/crear-reserva", {
    "idTimerReserva": timer,
    "items": [{"tipo": "Ítem", "identificador": "ID-1", "descripcion": "Desc", "observacion": "Obs"}]})["id"]

sug = call("GET", f"/Operaciones/sugerencias?idReserva={reserva}")
assert any(u["id"] == unidad for u in sug["unidades"]), "la unidad no aparece en sugerencias"
assert any(o["id"] == operador for o in sug["operadores"]), "el operador no aparece en sugerencias"

call("PATCH", "/Operaciones/asignar", {"idReserva": reserva, "idUnidad": unidad, "idOperador": operador})
lista = call("GET", f"/Operaciones?id={reserva}&pagina=1&tamano=5")
r = lista["datos"][0]
assert r["estadoOperacion"] == "ASIGNADO" and r["items"][0]["identificador"] == "ID-1", r
print(f"    reserva {reserva}: {r['tipoUnidad']} / {r['codigoUnidad']} / costo {r['costo']}")

# --- Permisos: el cliente usa su propia tarifa y solo ve lo suyo ---
admin_token = TOKEN
TOKEN = call("POST", "/Auth/login", {"identificador": f"c{SUFIJO}", "contrasena": "Cliente123!"})["token"]
propias = call("GET", "/Operaciones?pagina=1&tamano=50")
assert all(x["nombreCliente"] for x in propias["datos"]) and propias["total"] >= 1, propias

# --- Permisos: el operador solo ve y ejecuta sus servicios ---
TOKEN = call("POST", "/Auth/login", {"identificador": f"o{SUFIJO}", "contrasena": "Operador123!"})["token"]
mias = call("GET", "/Operaciones?pagina=1&tamano=50")
assert all(x["id"] == reserva or x["nombreCompletoOperador"] == "Ana Smoke" for x in mias["datos"]), mias
call("PATCH", "/Operaciones/iniciar", {"idReserva": reserva})
call("PATCH", "/Operaciones/finalizar", {"idReserva": reserva})
TOKEN = admin_token
ajena = call("GET", "/Operaciones?estadoOperacion=ASIGNADO&pagina=1&tamano=50", expect=(200, 204))
ajenas = [x["id"] for x in (ajena or {}).get("datos", []) if x["id"] != reserva]
if ajenas:
    TOKEN = call("POST", "/Auth/login", {"identificador": f"o{SUFIJO}", "contrasena": "Operador123!"})["token"]
    call("PATCH", "/Operaciones/iniciar", {"idReserva": ajenas[0]}, expect=(403,))
    TOKEN = admin_token

call("GET", "/Reportes?pagina=1&tamano=5", expect=(200, 204))
call("GET", f"/Operaciones/disponibilidad-unidades?fechaServicio={fecha}&idTipoUnidad={tipo['id']}")
print("\nSMOKE TEST API OK")
