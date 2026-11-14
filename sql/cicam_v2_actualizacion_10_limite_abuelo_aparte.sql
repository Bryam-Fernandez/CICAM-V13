-- =====================================================================
-- CICAM - Actualizacion 10: limite de integrantes SIN contar al adulto mayor.
-- Gratuito: 2 integrantes (el familiar creador + 1 mas) y el abuelo aparte = 3 por grupo.
-- Premium: 15 integrantes, tambien sin contar al abuelo.
-- Ejecutala UNA vez sobre cicam_v3 (reemplaza el trigger de la actualizacion 9).
-- =====================================================================
USE cicam_v3;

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
