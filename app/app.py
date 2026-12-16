"""API de stock de una yerbería.

Endpoints:
  GET  /                -> info de la API
  GET  /salud           -> estado de la API y de la base (lo usa el HEALTHCHECK)
  GET  /productos       -> lista de productos con su stock
  POST /productos       -> alta de producto
  GET  /movimientos     -> últimos movimientos de stock
  POST /movimientos     -> entrada o salida de stock (no deja stock negativo)
"""

import os

import psycopg
from flask import Flask, jsonify, request
from psycopg.rows import dict_row

app = Flask(__name__)
app.json.ensure_ascii = False  # que "Unión" no salga como "Uni\u00f3n"


def conectar():
    """Abre una conexión nueva con el usuario de la app (no el admin)."""
    return psycopg.connect(
        host=os.environ.get("DB_HOST", "db"),
        port=int(os.environ.get("DB_PORT", "5432")),
        dbname=os.environ["DB_NAME"],
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        connect_timeout=3,
        row_factory=dict_row,
    )


def error(mensaje, codigo=400):
    return jsonify({"error": mensaje}), codigo


def leer_json():
    """Devuelve el cuerpo como dict, o None si no es JSON válido en UTF-8."""
    datos = request.get_json(silent=True)
    return datos if isinstance(datos, dict) else None


@app.get("/")
def inicio():
    return jsonify(
        {
            "proyecto": "Stock Yerbería - TP integrador EVI 2026",
            "endpoints": ["/salud", "/productos", "/movimientos"],
        }
    )


@app.get("/salud")
def salud():
    try:
        with conectar() as conn:
            conn.execute("SELECT 1")
        return jsonify({"api": "ok", "base": "ok"})
    except psycopg.Error as e:
        # 503 para que el healthcheck marque el contenedor como unhealthy
        return jsonify({"api": "ok", "base": "error", "detalle": str(e).strip()}), 503


@app.get("/productos")
def listar_productos():
    with conectar() as conn:
        filas = conn.execute(
            "SELECT id, nombre, marca, peso_g, precio::float AS precio, stock "
            "FROM productos ORDER BY id"
        ).fetchall()
    return jsonify(filas)


@app.post("/productos")
def crear_producto():
    datos = leer_json()
    if datos is None:
        return error("el cuerpo tiene que ser un objeto JSON válido en UTF-8")
    faltan = [c for c in ("nombre", "marca", "peso_g", "precio") if c not in datos]
    if faltan:
        return error(f"faltan campos: {', '.join(faltan)}")
    try:
        with conectar() as conn:
            fila = conn.execute(
                "INSERT INTO productos (nombre, marca, peso_g, precio, stock) "
                "VALUES (%s, %s, %s, %s, %s) "
                "RETURNING id, nombre, marca, peso_g, precio::float AS precio, stock",
                (
                    datos["nombre"],
                    datos["marca"],
                    int(datos["peso_g"]),
                    datos["precio"],
                    int(datos.get("stock", 0)),
                ),
            ).fetchone()
        return jsonify(fila), 201
    except (ValueError, psycopg.errors.CheckViolation, psycopg.errors.InvalidTextRepresentation):
        return error("datos inválidos (peso, precio y stock tienen que ser números >= 0)")


@app.get("/movimientos")
def listar_movimientos():
    with conectar() as conn:
        filas = conn.execute(
            "SELECT m.id, m.producto_id, p.nombre AS producto, m.tipo, m.cantidad, "
            "m.nota, to_char(m.fecha, 'YYYY-MM-DD HH24:MI:SS') AS fecha "
            "FROM movimientos m JOIN productos p ON p.id = m.producto_id "
            "ORDER BY m.id DESC LIMIT 50"
        ).fetchall()
    return jsonify(filas)


@app.post("/movimientos")
def registrar_movimiento():
    datos = leer_json()
    if datos is None:
        return error("el cuerpo tiene que ser un objeto JSON válido en UTF-8")
    tipo = datos.get("tipo")
    if tipo not in ("entrada", "salida"):
        return error("tipo tiene que ser 'entrada' o 'salida'")
    try:
        producto_id = int(datos["producto_id"])
        cantidad = int(datos["cantidad"])
    except (KeyError, ValueError, TypeError):
        return error("producto_id y cantidad son obligatorios y numéricos")
    if cantidad <= 0:
        return error("cantidad tiene que ser mayor a 0")

    delta = cantidad if tipo == "entrada" else -cantidad
    with conectar() as conn:
        # Stock y movimiento en la misma transacción: se graban los dos o ninguno.
        prod = conn.execute(
            "UPDATE productos SET stock = stock + %s "
            "WHERE id = %s AND stock + %s >= 0 RETURNING id, nombre, stock",
            (delta, producto_id, delta),
        ).fetchone()
        if prod is None:
            existe = conn.execute(
                "SELECT stock FROM productos WHERE id = %s", (producto_id,)
            ).fetchone()
            if existe is None:
                return error("el producto no existe", 404)
            return error(f"stock insuficiente (hay {existe['stock']})", 409)
        conn.execute(
            "INSERT INTO movimientos (producto_id, tipo, cantidad, nota) "
            "VALUES (%s, %s, %s, %s)",
            (producto_id, tipo, cantidad, datos.get("nota")),
        )
    return jsonify({"producto": prod, "movimiento": tipo, "cantidad": cantidad}), 201
