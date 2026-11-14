-- =====================================================================
-- CICAM v2 - ACTUALIZACION 3: grupos sin adulto inicial, codigo reutilizable y pagos
-- Ejecuta este script UNA SOLA VEZ si ya tienes la base cicam_v3 creada con una version anterior.
-- (Si prefieres empezar de cero, ejecuta cicam_v2_bd.sql: borra los datos de prueba.)
-- Requiere haber ejecutado antes las actualizaciones de notificaciones y de solicitudes.
-- No borra ningun dato existente.
-- =====================================================================
USE cicam_v3;

-- 1) Un grupo se crea primero y el adulto mayor se agrega despues
ALTER TABLE grupos MODIFY adulto_mayor_id BIGINT NULL;

-- 2) El codigo de acceso puede no vencer y se usa sin limite
ALTER TABLE codigos_acceso MODIFY fecha_expira DATETIME(6) NULL;

-- 3) Los planes pagados tienen fecha de fin de vigencia
ALTER TABLE suscripciones ADD COLUMN fecha_fin DATETIME(6) NULL COMMENT 'Fin de la vigencia del plan; vacio = sin vencimiento';

-- 4) El limite de integrantes solo cuenta planes PREMIUM vigentes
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
    SET v_limite = IF(v_premium > 0, 15, 7);

    SELECT COUNT(*) INTO v_total FROM grupo_integrantes WHERE grupo_id = NEW.grupo_id;
    IF v_total >= v_limite THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Se alcanzo el limite de integrantes del plan del grupo';
    END IF;
END$$
DELIMITER ;
