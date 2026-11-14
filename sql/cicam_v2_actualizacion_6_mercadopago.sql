-- Ejecutar UNA VEZ solo si ya habias ejecutado la version anterior de cicam_v2_actualizacion_5_chatbot_pagos.sql
-- (la que creaba pagos.culqi_charge_id). Si ejecutaste la version nueva de la 5 o recreaste la base con
-- cicam_v2_bd.sql, NO ejecutes este script.
USE cicam_v3;

ALTER TABLE pagos
    CHANGE culqi_charge_id referencia VARCHAR(100) NOT NULL,
    MODIFY email VARCHAR(150) NULL,
    ADD COLUMN proveedor VARCHAR(20) NOT NULL DEFAULT 'MERCADOPAGO' AFTER email;
