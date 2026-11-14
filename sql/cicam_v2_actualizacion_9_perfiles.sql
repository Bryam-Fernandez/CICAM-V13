-- =====================================================================
-- CICAM - Actualizacion 9: perfiles de usuario (adulto mayor, familiar y cuidador)
-- Ejecutala UNA sola vez sobre la base cicam_v3 que ya tienes.
-- (Las columnas foto de medicamentos y citas vienen de cicam_v2_actualizacion_4_mejoras.sql;
--  si nunca la ejecutaste, ejecutala antes que esta.)
-- =====================================================================
USE cicam_v3;

CREATE TABLE IF NOT EXISTS perfiles (
    usuario_id                  BIGINT        NOT NULL,
    foto                        LONGTEXT      NULL,
    telefono                    VARCHAR(30)   NULL,
    direccion                   VARCHAR(200)  NULL,
    acerca_de                   VARCHAR(1000) NULL,
    parentesco                  VARCHAR(60)   NULL COMMENT 'Solo familiar',
    experiencia                 VARCHAR(1000) NULL COMMENT 'Solo cuidador',
    disponibilidad              VARCHAR(300)  NULL COMMENT 'Solo cuidador',
    grupo_sanguineo             VARCHAR(10)   NULL COMMENT 'Solo adulto mayor',
    alergias                    VARCHAR(1000) NULL COMMENT 'Solo adulto mayor',
    condiciones_medicas         VARCHAR(1000) NULL COMMENT 'Solo adulto mayor',
    estado_salud                VARCHAR(1000) NULL COMMENT 'Solo adulto mayor',
    seguro_medico               VARCHAR(150)  NULL COMMENT 'Solo adulto mayor',
    contacto_emergencia_nombre  VARCHAR(120)  NULL COMMENT 'Solo adulto mayor',
    contacto_emergencia_telefono VARCHAR(30)  NULL COMMENT 'Solo adulto mayor',
    actualizado                 DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (usuario_id),
    CONSTRAINT fk_perfiles_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Limite de integrantes por grupo, SIN contar al adulto mayor (va aparte):
-- 2 con plan GRATUITO (antes 7) = el familiar creador + 1 mas; 15 con PREMIUM activo.
-- El adulto mayor siempre puede entrar a su grupo. Los grupos que ya tengan mas integrantes se conservan;
-- solo se bloquea agregar mas.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_integrantes_validar;
DELIMITER $$
CREATE TRIGGER trg_integrantes_validar
BEFORE INSERT ON grupo_integrantes
FOR EACH ROW
BEGIN
    DECLARE v_rol     VARCHAR(20);
    DECLARE v_adulto  BIGINT;
    DECLARE v_creador BIGINT;
    DECLARE v_premium INT;
    DECLARE v_limite  INT;
    DECLARE v_total   INT;

    SELECT rol INTO v_rol FROM usuarios WHERE id = NEW.usuario_id;
    SELECT adulto_mayor_id, creado_por_id INTO v_adulto, v_creador
      FROM grupos WHERE id = NEW.grupo_id;

    IF v_rol = 'ADULTO_MAYOR' AND NEW.usuario_id <> v_adulto THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Un grupo solo puede incluir a su propio adulto mayor';
    END IF;

    SELECT COUNT(*) INTO v_premium
      FROM suscripciones
     WHERE usuario_id = v_creador AND plan = 'PREMIUM' AND estado = 'ACTIVA'
       AND (fecha_fin IS NULL OR fecha_fin > NOW(6));
    -- Limite SIN contar al adulto mayor (va aparte): 2 con plan GRATUITO, 15 con PREMIUM activo.
    SET v_limite = IF(v_premium > 0, 15, 2);

    IF v_rol <> 'ADULTO_MAYOR' THEN
        SELECT COUNT(*) INTO v_total
          FROM grupo_integrantes gi JOIN usuarios u ON u.id = gi.usuario_id
         WHERE gi.grupo_id = NEW.grupo_id AND u.rol <> 'ADULTO_MAYOR';
        IF v_total >= v_limite THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Se alcanzo el limite de integrantes del plan del grupo';
        END IF;
    END IF;
END$$
DELIMITER ;
