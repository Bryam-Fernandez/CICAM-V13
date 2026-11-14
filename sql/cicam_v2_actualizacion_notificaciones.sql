-- =====================================================================
-- CICAM v2 - ACTUALIZACION: notificaciones push y recordatorios
-- Ejecuta este script UNA SOLA VEZ si ya tienes la base cicam_v3 creada.
-- (Si vas a crear la base desde cero, usa cicam_v2_bd.sql, que ya lo incluye.)
-- No borra ningun dato existente.
-- =====================================================================
USE cicam_v3;

-- ---------------------------------------------------------------------
-- DISPOSITIVOS: celulares registrados para recibir notificaciones push
-- (token de Firebase Cloud Messaging). Un celular pertenece a un solo usuario.
-- ---------------------------------------------------------------------
CREATE TABLE dispositivos (
    id              BIGINT       NOT NULL AUTO_INCREMENT,
    usuario_id      BIGINT       NOT NULL,
    token_fcm       VARCHAR(255) NOT NULL,
    fecha_registro  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uk_dispositivos_token (token_fcm),
    KEY idx_dispositivos_usuario (usuario_id),
    CONSTRAINT fk_dispositivos_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- RECORDATORIOS_ENVIADOS: evita repetir recordatorios automaticos.
-- tipo: CITA_24H, CITA_2H o MEDICAMENTO.
-- ocurrencia: fecha y hora de la cita, o de la toma programada del medicamento.
-- ---------------------------------------------------------------------
CREATE TABLE recordatorios_enviados (
    id             BIGINT      NOT NULL AUTO_INCREMENT,
    tipo           VARCHAR(30) NOT NULL,
    referencia_id  BIGINT      NOT NULL,
    ocurrencia     DATETIME(6) NOT NULL,
    fecha_envio    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uk_recordatorio (tipo, referencia_id, ocurrencia),
    CONSTRAINT ck_recordatorio_tipo CHECK (tipo IN ('CITA_24H', 'CITA_2H', 'MEDICAMENTO'))
) ENGINE=InnoDB;
