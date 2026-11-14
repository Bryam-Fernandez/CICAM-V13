-- =====================================================================
-- CICAM - Actualizacion 8: chat del grupo (familiares y cuidadores)
-- Ejecutala UNA sola vez sobre la base cicam_v3 que ya tienes
-- (si recreas la base con cicam_v2_bd.sql NO hace falta: ya incluye la tabla).
-- =====================================================================
USE cicam_v3;

CREATE TABLE IF NOT EXISTS grupo_mensajes (
    id         BIGINT        NOT NULL AUTO_INCREMENT,
    grupo_id   BIGINT        NOT NULL,
    autor_id   BIGINT        NOT NULL,
    texto      VARCHAR(1000) NOT NULL,
    fecha      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    KEY idx_gmsg_grupo (grupo_id, id),
    CONSTRAINT fk_gmsg_grupo FOREIGN KEY (grupo_id) REFERENCES grupos (id) ON DELETE CASCADE,
    CONSTRAINT fk_gmsg_autor FOREIGN KEY (autor_id) REFERENCES usuarios (id) ON DELETE CASCADE
) ENGINE=InnoDB;
