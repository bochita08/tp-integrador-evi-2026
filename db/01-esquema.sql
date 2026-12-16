-- Se ejecuta SOLO la primera vez, cuando el volumen pgdata está vacío
-- (lo hace el entrypoint oficial de postgres desde /docker-entrypoint-initdb.d).

CREATE TABLE productos (
    id      SERIAL PRIMARY KEY,
    nombre  TEXT          NOT NULL,
    marca   TEXT          NOT NULL,
    peso_g  INTEGER       NOT NULL CHECK (peso_g > 0),
    precio  NUMERIC(10,2) NOT NULL CHECK (precio >= 0),
    stock   INTEGER       NOT NULL DEFAULT 0 CHECK (stock >= 0)
);

CREATE TABLE movimientos (
    id          SERIAL PRIMARY KEY,
    producto_id INTEGER     NOT NULL REFERENCES productos(id),
    tipo        TEXT        NOT NULL CHECK (tipo IN ('entrada', 'salida')),
    cantidad    INTEGER     NOT NULL CHECK (cantidad > 0),
    nota        TEXT,
    fecha       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Datos de prueba ficticios (precios inventados, no son de ningún comercio real)
INSERT INTO productos (nombre, marca, peso_g, precio, stock) VALUES
    ('Yerba con palo',        'Marca A', 1000, 4500.00, 20),
    ('Yerba sin palo',        'Marca B',  500, 2900.00, 15),
    ('Yerba compuesta',       'Marca C',  500, 3200.00, 10),
    ('Mate de calabaza',      'Artesanal',  1, 8000.00,  5),
    ('Bombilla de alpaca',    'Artesanal',  1, 6500.00,  8);
