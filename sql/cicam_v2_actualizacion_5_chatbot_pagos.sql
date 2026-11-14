-- Ejecutar UNA VEZ sobre la base cicam_v3 existente (antes de iniciar el backend actualizado).
-- Agrega: conversaciones persistentes del asistente de IA y registro de pagos reales (Culqi).
USE cicam_v3;

CREATE TABLE IF NOT EXISTS chat_sesiones (
    id                   BIGINT       NOT NULL AUTO_INCREMENT,
    usuario_id           BIGINT       NOT NULL,
    grupo_id             BIGINT       NOT NULL,
    titulo               VARCHAR(80)  NOT NULL,
    fijado               TINYINT(1)   NOT NULL DEFAULT 0,
    fecha_creacion       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_actualizacion  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    KEY idx_chat_ses_usuario (usuario_id, grupo_id, fijado, fecha_actualizacion),
    CONSTRAINT fk_chat_ses_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id) ON DELETE CASCADE,
    CONSTRAINT fk_chat_ses_grupo   FOREIGN KEY (grupo_id)   REFERENCES grupos (id)   ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS chat_mensajes (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    sesion_id   BIGINT       NOT NULL,
    rol         VARCHAR(10)  NOT NULL,
    contenido   TEXT         NOT NULL,
    fecha       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    KEY idx_chat_msg_sesion (sesion_id, id),
    CONSTRAINT fk_chat_msg_sesion FOREIGN KEY (sesion_id) REFERENCES chat_sesiones (id) ON DELETE CASCADE,
    CONSTRAINT ck_chat_msg_rol CHECK (rol IN ('USER', 'BOT'))
) ENGINE=InnoDB;

-- Un registro por cada pago APROBADO (Mercado Pago). Nunca se guardan datos de tarjeta.
CREATE TABLE IF NOT EXISTS pagos (
    id               BIGINT        NOT NULL AUTO_INCREMENT,
    usuario_id       BIGINT        NOT NULL,
    suscripcion_id   BIGINT        NULL,
    plan             VARCHAR(20)   NOT NULL,
    monto            DECIMAL(10,2) NOT NULL,
    moneda           VARCHAR(3)    NOT NULL DEFAULT 'PEN',
    email            VARCHAR(150)  NULL,
    proveedor        VARCHAR(20)   NOT NULL DEFAULT 'MERCADOPAGO',
    referencia       VARCHAR(100)  NOT NULL,
    fecha            DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_pagos_referencia (referencia),
    KEY idx_pagos_usuario (usuario_id, fecha),
    CONSTRAINT fk_pagos_usuario     FOREIGN KEY (usuario_id)     REFERENCES usuarios (id),
    CONSTRAINT fk_pagos_suscripcion FOREIGN KEY (suscripcion_id) REFERENCES suscripciones (id)
) ENGINE=InnoDB;
