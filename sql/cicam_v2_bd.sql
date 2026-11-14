-- =====================================================================
-- CICAM v2 - Cuidado Inteligente del Adulto Mayor
-- Script de base de datos definitivo (MySQL 8.0.16 o superior) - incluye notificaciones push
--
-- Perfiles: FAMILIAR, CUIDADOR, ADULTO_MAYOR
-- Un grupo = 1 adulto mayor + sus familiares + sus cuidadores
-- Limite de integrantes: 7 (plan GRATUITO) / 15 (plan PREMIUM)
-- Version con notificaciones, solicitudes, pagos y grupos sin adulto inicial, conversaciones del asistente y registro de pagos: 18 tablas
--
-- IMPORTANTE: usa la base "cicam_v3" para NO borrar la base "cicam" de la
-- primera version del proyecto.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS cicam_v3
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE cicam_v3;

-- Permite volver a ejecutar el script desde cero
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS pagos;
DROP TABLE IF EXISTS chat_mensajes;
DROP TABLE IF EXISTS chat_sesiones;
DROP TABLE IF EXISTS solicitudes_actividad;
DROP TABLE IF EXISTS recordatorios_enviados;
DROP TABLE IF EXISTS dispositivos;
DROP TABLE IF EXISTS sesiones;
DROP TABLE IF EXISTS codigos_acceso;
DROP TABLE IF EXISTS cuidador_permisos;
DROP TABLE IF EXISTS suscripciones;
DROP TABLE IF EXISTS notificaciones;
DROP TABLE IF EXISTS medicamentos;
DROP TABLE IF EXISTS citas;
DROP TABLE IF EXISTS historial_actividad;
DROP TABLE IF EXISTS actividades;
DROP TABLE IF EXISTS grupo_integrantes;
DROP TABLE IF EXISTS grupos;
DROP TABLE IF EXISTS usuarios;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- USUARIOS
-- FAMILIAR y CUIDADOR se registran con correo y contrasena.
-- ADULTO_MAYOR NO tiene correo ni contrasena: lo registra un familiar
-- y entra con un codigo de acceso.
-- ---------------------------------------------------------------------
CREATE TABLE usuarios (
    id                   BIGINT       NOT NULL AUTO_INCREMENT,
    nombre               VARCHAR(120) NOT NULL,
    email                VARCHAR(160) NULL,
    password             VARCHAR(255) NULL COMMENT 'Hash BCrypt',
    rol                  VARCHAR(20)  NOT NULL,
    fecha_nacimiento     DATE         NULL,
    consentimiento_datos BIT(1)       NOT NULL DEFAULT b'0' COMMENT 'Ley N.° 29733',
    registrado_por_id    BIGINT       NULL COMMENT 'Familiar que registro al adulto mayor',
    fecha_registro       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uk_usuarios_email (email),
    KEY idx_usuarios_registrador (registrado_por_id),
    CONSTRAINT fk_usuarios_registrador FOREIGN KEY (registrado_por_id) REFERENCES usuarios (id),
    CONSTRAINT ck_usuarios_rol CHECK (rol IN ('FAMILIAR', 'CUIDADOR', 'ADULTO_MAYOR')),
    CONSTRAINT ck_usuarios_credenciales CHECK (
        (rol = 'ADULTO_MAYOR' AND email IS NULL AND password IS NULL)
        OR (rol IN ('FAMILIAR', 'CUIDADOR') AND email IS NOT NULL AND password IS NOT NULL)),
    CONSTRAINT ck_usuarios_adulto CHECK (
        rol <> 'ADULTO_MAYOR' OR (fecha_nacimiento IS NOT NULL AND registrado_por_id IS NOT NULL))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- SUSCRIPCIONES (estructura de referencia; sin logica de pagos)
-- El plan vigente de un familiar = su suscripcion ACTIVA. Sin ninguna
-- suscripcion ACTIVA de PREMIUM, se considera plan GRATUITO.
-- ---------------------------------------------------------------------
CREATE TABLE suscripciones (
    id               BIGINT       NOT NULL AUTO_INCREMENT,
    usuario_id       BIGINT       NOT NULL,
    plan             VARCHAR(20)  NOT NULL,
    estado           VARCHAR(20)  NOT NULL,
    culqi_charge_id  VARCHAR(255) NULL COMMENT 'Id del cargo en Culqi; nunca datos de tarjeta',
    fecha            DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_fin        DATETIME(6)  NULL COMMENT 'Fin de la vigencia del plan; vacio = sin vencimiento',
    origen           VARCHAR(10)  NOT NULL DEFAULT 'PAGO' COMMENT 'PAGO = pago en Mercado Pago; PRUEBA = prueba gratuita de Premium (una por familiar)',
    PRIMARY KEY (id),
    KEY idx_susc_usuario (usuario_id, plan, estado),
    CONSTRAINT fk_susc_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id),
    CONSTRAINT ck_susc_plan   CHECK (plan IN ('GRATUITO', 'PREMIUM')),
    CONSTRAINT ck_susc_estado CHECK (estado IN ('PENDIENTE_PAGO', 'ACTIVA', 'CANCELADA')),
    CONSTRAINT ck_susc_origen CHECK (origen IN ('PAGO', 'PRUEBA'))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- GRUPOS: un grupo por adulto mayor (adulto_mayor_id es UNICO).
-- Un familiar puede crear varios grupos (uno por cada adulto mayor).
-- ---------------------------------------------------------------------
CREATE TABLE grupos (
    id               BIGINT       NOT NULL AUTO_INCREMENT,
    nombre           VARCHAR(120) NOT NULL,
    adulto_mayor_id  BIGINT       NULL COMMENT 'Vacio hasta que un familiar agrega al adulto mayor',
    creado_por_id    BIGINT       NOT NULL COMMENT 'Familiar que creo el grupo; su plan define el limite',
    fecha_creacion   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uk_grupos_adulto (adulto_mayor_id),
    KEY idx_grupos_creador (creado_por_id),
    CONSTRAINT fk_grupos_adulto  FOREIGN KEY (adulto_mayor_id) REFERENCES usuarios (id),
    CONSTRAINT fk_grupos_creador FOREIGN KEY (creado_por_id)   REFERENCES usuarios (id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- GRUPO_INTEGRANTES: familiares, cuidadores y el adulto mayor del grupo.
-- (Reemplaza a "cuidador_adulto" de la version anterior.)
-- ---------------------------------------------------------------------
CREATE TABLE grupo_integrantes (
    grupo_id         BIGINT      NOT NULL,
    usuario_id       BIGINT      NOT NULL,
    agregado_por_id  BIGINT      NOT NULL,
    fecha_ingreso    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (grupo_id, usuario_id),
    KEY idx_integrantes_usuario (usuario_id),
    KEY idx_integrantes_agregador (agregado_por_id),
    CONSTRAINT fk_integrantes_grupo     FOREIGN KEY (grupo_id)        REFERENCES grupos (id),
    CONSTRAINT fk_integrantes_usuario   FOREIGN KEY (usuario_id)      REFERENCES usuarios (id),
    CONSTRAINT fk_integrantes_agregador FOREIGN KEY (agregado_por_id) REFERENCES usuarios (id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- CUIDADOR_PERMISOS: permisos que un FAMILIAR otorga o retira a un
-- CUIDADOR dentro de un grupo. Queda VACIA: no se define ningun permiso
-- adicional hasta que sea aprobado.
-- ---------------------------------------------------------------------
CREATE TABLE cuidador_permisos (
    id                BIGINT       NOT NULL AUTO_INCREMENT,
    grupo_id          BIGINT       NOT NULL,
    cuidador_id       BIGINT       NOT NULL,
    permiso           VARCHAR(50)  NOT NULL,
    otorgado_por_id   BIGINT       NOT NULL,
    fecha_otorgado    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_retiro      DATETIME(6)  NULL,
    retirado_por_id   BIGINT       NULL,
    PRIMARY KEY (id),
    KEY idx_perm_grupo_cuidador (grupo_id, cuidador_id),
    KEY idx_perm_otorgante (otorgado_por_id),
    KEY idx_perm_retirante (retirado_por_id),
    CONSTRAINT fk_perm_grupo      FOREIGN KEY (grupo_id)        REFERENCES grupos (id),
    CONSTRAINT fk_perm_cuidador   FOREIGN KEY (cuidador_id)     REFERENCES usuarios (id),
    CONSTRAINT fk_perm_otorgante  FOREIGN KEY (otorgado_por_id) REFERENCES usuarios (id),
    CONSTRAINT fk_perm_retirante  FOREIGN KEY (retirado_por_id) REFERENCES usuarios (id),
    CONSTRAINT ck_perm_retiro CHECK (
        (fecha_retiro IS NULL AND retirado_por_id IS NULL)
        OR (fecha_retiro IS NOT NULL AND retirado_por_id IS NOT NULL))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- CODIGOS_ACCESO: codigo unico con el que el adulto mayor entra a su perfil.
-- Solo se guarda el hash SHA-256 (hexadecimal) del codigo, nunca el codigo.
-- Un codigo se usa una sola vez, expira y se bloquea tras varios intentos.
-- ---------------------------------------------------------------------
CREATE TABLE codigos_acceso (
    id                BIGINT      NOT NULL AUTO_INCREMENT,
    adulto_mayor_id   BIGINT      NOT NULL,
    codigo_hash       VARCHAR(64) NOT NULL,
    generado_por_id   BIGINT      NOT NULL,
    fecha_generado    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_expira      DATETIME(6) NULL COMMENT 'Vacio = el codigo no vence',
    fecha_uso         DATETIME(6) NULL COMMENT 'Ultimo uso (el codigo se puede usar sin limite)',
    estado            VARCHAR(20) NOT NULL DEFAULT 'ACTIVO',
    intentos_fallidos INT         NOT NULL DEFAULT 0,
    bloqueado_hasta   DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_codigos_hash (codigo_hash),
    KEY idx_codigos_adulto (adulto_mayor_id, estado),
    KEY idx_codigos_generador (generado_por_id),
    CONSTRAINT fk_codigos_adulto    FOREIGN KEY (adulto_mayor_id) REFERENCES usuarios (id),
    CONSTRAINT fk_codigos_generador FOREIGN KEY (generado_por_id) REFERENCES usuarios (id),
    CONSTRAINT ck_codigos_estado CHECK (estado IN ('ACTIVO', 'USADO', 'EXPIRADO', 'REVOCADO')),
    CONSTRAINT ck_codigos_intentos CHECK (intentos_fallidos >= 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- SESIONES: tokens de renovacion para la sesion persistente.
-- Se guarda solo el hash; "revocada" permite cerrar la sesion desde el servidor.
-- ---------------------------------------------------------------------
CREATE TABLE sesiones (
    id              BIGINT      NOT NULL AUTO_INCREMENT,
    usuario_id      BIGINT      NOT NULL,
    token_hash      VARCHAR(64) NOT NULL,
    fecha_creacion  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_expira    DATETIME(6) NOT NULL,
    revocada        BIT(1)      NOT NULL DEFAULT b'0',
    PRIMARY KEY (id),
    UNIQUE KEY uk_sesiones_token (token_hash),
    KEY idx_sesiones_usuario (usuario_id),
    CONSTRAINT fk_sesiones_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- ACTIVIDADES
-- Solo un FAMILIAR las crea, modifica o elimina (la validacion de rol la
-- hace el backend). cuidador_responsable_id NULL = actividad sin asignar.
-- Borrado logico: "eliminada" = 1 oculta la actividad sin perder su historial.
-- ---------------------------------------------------------------------
CREATE TABLE actividades (
    id                       BIGINT       NOT NULL AUTO_INCREMENT,
    descripcion              VARCHAR(500) NOT NULL,
    fecha_limite             DATETIME(6)  NOT NULL,
    estado                   VARCHAR(20)  NOT NULL DEFAULT 'PENDIENTE',
    adulto_mayor_id          BIGINT       NOT NULL,
    cuidador_responsable_id  BIGINT       NULL,
    creada_por_id            BIGINT       NOT NULL COMMENT 'Familiar que la creo',
    fecha_creacion           DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    fecha_completada         DATETIME(6)  NULL,
    eliminada                BIT(1)       NOT NULL DEFAULT b'0',
    fecha_eliminacion        DATETIME(6)  NULL,
    PRIMARY KEY (id),
    KEY idx_act_adulto_estado (adulto_mayor_id, estado, fecha_limite),
    KEY idx_act_responsable (cuidador_responsable_id),
    KEY idx_act_creador (creada_por_id),
    CONSTRAINT fk_act_adulto      FOREIGN KEY (adulto_mayor_id)         REFERENCES usuarios (id),
    CONSTRAINT fk_act_responsable FOREIGN KEY (cuidador_responsable_id) REFERENCES usuarios (id),
    CONSTRAINT fk_act_creador     FOREIGN KEY (creada_por_id)           REFERENCES usuarios (id),
    CONSTRAINT ck_act_estado CHECK (estado IN ('PENDIENTE', 'COMPLETADA', 'VENCIDA')),
    CONSTRAINT ck_act_completada CHECK (estado <> 'COMPLETADA' OR fecha_completada IS NOT NULL),
    CONSTRAINT ck_act_eliminada CHECK (eliminada = b'0' OR fecha_eliminacion IS NOT NULL)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- HISTORIAL_ACTIVIDAD: cambios de estado de cada actividad.
-- origen MANUAL  = lo hizo una persona (autor_id obligatorio)
-- origen SISTEMA = vencimiento automatico (autor_id vacio)
-- ---------------------------------------------------------------------
CREATE TABLE historial_actividad (
    id               BIGINT      NOT NULL AUTO_INCREMENT,
    actividad_id     BIGINT      NOT NULL,
    estado_anterior  VARCHAR(20) NULL COMMENT 'Vacio cuando la actividad se acaba de crear',
    estado_nuevo     VARCHAR(20) NOT NULL,
    fecha            DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    origen           VARCHAR(20) NOT NULL,
    autor_id         BIGINT      NULL,
    PRIMARY KEY (id),
    KEY idx_hist_actividad (actividad_id, fecha),
    KEY idx_hist_autor (autor_id),
    CONSTRAINT fk_hist_actividad FOREIGN KEY (actividad_id) REFERENCES actividades (id),
    CONSTRAINT fk_hist_autor     FOREIGN KEY (autor_id)     REFERENCES usuarios (id),
    CONSTRAINT ck_hist_anterior CHECK (estado_anterior IS NULL OR estado_anterior IN ('PENDIENTE', 'COMPLETADA', 'VENCIDA')),
    CONSTRAINT ck_hist_nuevo    CHECK (estado_nuevo IN ('PENDIENTE', 'COMPLETADA', 'VENCIDA')),
    CONSTRAINT ck_hist_origen   CHECK (origen IN ('MANUAL', 'SISTEMA')),
    CONSTRAINT ck_hist_autor    CHECK (
        (origen = 'SISTEMA' AND autor_id IS NULL)
        OR (origen = 'MANUAL' AND autor_id IS NOT NULL))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- CITAS: solo el familiar las administra (lo valida el backend).
-- ---------------------------------------------------------------------
CREATE TABLE citas (
    id               BIGINT       NOT NULL AUTO_INCREMENT,
    adulto_mayor_id  BIGINT       NOT NULL,
    titulo           VARCHAR(200) NOT NULL,
    lugar            VARCHAR(200) NOT NULL,
    fecha_hora       DATETIME(6)  NOT NULL,
    estado           VARCHAR(20)  NOT NULL DEFAULT 'PROGRAMADA',
    PRIMARY KEY (id),
    KEY idx_citas_adulto (adulto_mayor_id, fecha_hora),
    CONSTRAINT fk_citas_adulto FOREIGN KEY (adulto_mayor_id) REFERENCES usuarios (id),
    CONSTRAINT ck_citas_estado CHECK (estado IN ('PROGRAMADA', 'REPROGRAMADA', 'CANCELADA'))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- MEDICAMENTOS: solo el familiar los administra (lo valida el backend).
-- Solo registro y consulta; no hay diagnosticos ni recomendaciones.
-- ---------------------------------------------------------------------
CREATE TABLE medicamentos (
    id               BIGINT       NOT NULL AUTO_INCREMENT,
    adulto_mayor_id  BIGINT       NOT NULL,
    nombre           VARCHAR(150) NOT NULL,
    dosis            VARCHAR(100) NOT NULL,
    horarios         VARCHAR(200) NOT NULL COMMENT 'Ej.: 08:00, 20:00',
    PRIMARY KEY (id),
    KEY idx_med_adulto (adulto_mayor_id),
    CONSTRAINT fk_med_adulto FOREIGN KEY (adulto_mayor_id) REFERENCES usuarios (id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- NOTIFICACIONES
-- ---------------------------------------------------------------------
CREATE TABLE notificaciones (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    usuario_id  BIGINT       NOT NULL,
    mensaje     VARCHAR(500) NOT NULL,
    fecha       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    leida       BIT(1)       NOT NULL DEFAULT b'0',
    PRIMARY KEY (id),
    KEY idx_notif_usuario (usuario_id, fecha),
    CONSTRAINT fk_notif_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- GRUPO_MENSAJES: chat del grupo entre familiares y cuidadores (todos los planes).
-- El plan gratuito ve los ultimos dias; Premium, todo el historial.
-- ---------------------------------------------------------------------
CREATE TABLE grupo_mensajes (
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
    CONSTRAINT ck_recordatorio_tipo CHECK (tipo IN ('CITA_7D', 'CITA_24H', 'CITA_2H', 'MEDICAMENTO', 'RESUMEN_SEMANAL', 'PRUEBA_FIN'))
) ENGINE=InnoDB;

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

-- ---------------------------------------------------------------------
-- ASISTENTE DE IA (conversaciones persistentes) y PAGOS (Culqi)
-- ---------------------------------------------------------------------

CREATE TABLE chat_sesiones (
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

CREATE TABLE chat_mensajes (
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
CREATE TABLE pagos (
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

-- Perfiles de usuario (actualizacion 9)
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

-- =====================================================================
-- DISPARADORES (red de seguridad en la base de datos)
-- El backend valida primero estas reglas; los disparadores impiden que
-- se salten si alguien inserta datos directamente en MySQL.
-- =====================================================================
DELIMITER $$

-- Integrantes: el adulto mayor debe ser el del grupo y no se supera el limite del plan
-- (sin contar al adulto mayor: 2 con plan GRATUITO; 15 si el familiar que creo el grupo tiene PREMIUM ACTIVA).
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

-- Permisos: solo un FAMILIAR del grupo otorga, y solo a un CUIDADOR del mismo grupo.
CREATE TRIGGER trg_permisos_otorgar
BEFORE INSERT ON cuidador_permisos
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1
                     FROM grupo_integrantes gi
                     JOIN usuarios u ON u.id = gi.usuario_id
                    WHERE gi.grupo_id = NEW.grupo_id
                      AND gi.usuario_id = NEW.otorgado_por_id
                      AND u.rol = 'FAMILIAR') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Solo un familiar del grupo puede otorgar permisos';
    END IF;

    IF NOT EXISTS (SELECT 1
                     FROM grupo_integrantes gi
                     JOIN usuarios u ON u.id = gi.usuario_id
                    WHERE gi.grupo_id = NEW.grupo_id
                      AND gi.usuario_id = NEW.cuidador_id
                      AND u.rol = 'CUIDADOR') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El permiso solo puede otorgarse a un cuidador del grupo';
    END IF;
END$$

-- Permisos: solo un FAMILIAR del grupo puede retirarlos.
CREATE TRIGGER trg_permisos_retirar
BEFORE UPDATE ON cuidador_permisos
FOR EACH ROW
BEGIN
    IF NEW.retirado_por_id IS NOT NULL
       AND (OLD.retirado_por_id IS NULL OR NEW.retirado_por_id <> OLD.retirado_por_id) THEN
        IF NOT EXISTS (SELECT 1
                         FROM grupo_integrantes gi
                         JOIN usuarios u ON u.id = gi.usuario_id
                        WHERE gi.grupo_id = NEW.grupo_id
                          AND gi.usuario_id = NEW.retirado_por_id
                          AND u.rol = 'FAMILIAR') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Solo un familiar del grupo puede retirar permisos';
        END IF;
    END IF;
END$$

DELIMITER ;

-- =====================================================================
-- PRUEBA RAPIDA (opcional): selecciona y ejecuta este bloque por separado.
-- Debe fallar en el ultimo INSERT con "Se alcanzo el limite de integrantes...".
-- Despues de probar, vuelve a ejecutar todo el script para dejar la base vacia.
-- =====================================================================
-- INSERT INTO usuarios (nombre, email, password, rol, consentimiento_datos)
--     VALUES ('Familiar Prueba', 'familiar@prueba.com', 'hash', 'FAMILIAR', b'1');
-- SET @f = LAST_INSERT_ID();
-- INSERT INTO usuarios (nombre, rol, fecha_nacimiento, registrado_por_id)
--     VALUES ('Adulto Prueba', 'ADULTO_MAYOR', '1950-01-01', @f);
-- SET @a = LAST_INSERT_ID();
-- INSERT INTO grupos (nombre, adulto_mayor_id, creado_por_id) VALUES ('Grupo prueba', @a, @f);
-- SET @g = LAST_INSERT_ID();
-- INSERT INTO grupo_integrantes (grupo_id, usuario_id, agregado_por_id) VALUES (@g, @f, @f), (@g, @a, @f);
-- INSERT INTO usuarios (nombre, email, password, rol, consentimiento_datos) VALUES
--     ('Cuidador 1', 'c1@prueba.com', 'hash', 'CUIDADOR', b'1'),
--     ('Cuidador 2', 'c2@prueba.com', 'hash', 'CUIDADOR', b'1'),
--     ('Cuidador 3', 'c3@prueba.com', 'hash', 'CUIDADOR', b'1'),
--     ('Cuidador 4', 'c4@prueba.com', 'hash', 'CUIDADOR', b'1'),
--     ('Cuidador 5', 'c5@prueba.com', 'hash', 'CUIDADOR', b'1'),
--     ('Cuidador 6', 'c6@prueba.com', 'hash', 'CUIDADOR', b'1');
-- SET @c = LAST_INSERT_ID();
-- INSERT INTO grupo_integrantes (grupo_id, usuario_id, agregado_por_id) VALUES
--     (@g, @c,     @f), (@g, @c + 1, @f), (@g, @c + 2, @f), (@g, @c + 3, @f), (@g, @c + 4, @f);  -- llega a 7
-- INSERT INTO grupo_integrantes (grupo_id, usuario_id, agregado_por_id) VALUES (@g, @c + 5, @f);  -- debe fallar (8.°)
