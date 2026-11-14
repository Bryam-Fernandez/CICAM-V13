-- =====================================================================
-- CICAM v2 - ACTUALIZACION 2: solicitudes a familiares para encargarse de actividades
-- Ejecuta este script UNA SOLA VEZ si ya tienes la base cicam_v3 creada.
-- (Si vas a crear la base desde cero, usa cicam_v2_bd.sql, que ya lo incluye.)
-- No borra ningun dato existente.
-- =====================================================================
USE cicam_v3;

-- ---------------------------------------------------------------------
-- SOLICITUDES_ACTIVIDAD: solicitud a un familiar para que se encargue de una
-- actividad. La actividad se crea aunque el familiar la rechace; si la acepta,
-- queda como su responsable (actividades.cuidador_responsable_id).
-- ---------------------------------------------------------------------
CREATE TABLE solicitudes_actividad (
    id                 BIGINT      NOT NULL AUTO_INCREMENT,
    actividad_id       BIGINT      NOT NULL,
    familiar_id        BIGINT      NOT NULL COMMENT 'Familiar al que se le pide encargarse',
    solicitada_por_id  BIGINT      NOT NULL COMMENT 'Familiar que hizo la solicitud',
    estado             VARCHAR(20) NOT NULL DEFAULT 'PENDIENTE',
    fecha_solicitud    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_respuesta    DATETIME(6) NULL,
    PRIMARY KEY (id),
    KEY idx_sol_actividad (actividad_id, estado),
    KEY idx_sol_familiar (familiar_id, estado),
    KEY idx_sol_solicitante (solicitada_por_id),
    CONSTRAINT fk_sol_actividad   FOREIGN KEY (actividad_id)      REFERENCES actividades (id),
    CONSTRAINT fk_sol_familiar    FOREIGN KEY (familiar_id)       REFERENCES usuarios (id),
    CONSTRAINT fk_sol_solicitante FOREIGN KEY (solicitada_por_id) REFERENCES usuarios (id),
    CONSTRAINT ck_sol_estado CHECK (estado IN ('PENDIENTE', 'ACEPTADA', 'RECHAZADA', 'CANCELADA'))
) ENGINE=InnoDB;
