-- =====================================================================
-- CICAM - Actualizacion 7: planes (prueba gratuita de Premium y ventajas Premium)
-- Ejecutala UNA sola vez sobre la base cicam_v3 que ya tienes
-- (si recreas la base con cicam_v2_bd.sql NO hace falta: ya incluye estos cambios).
-- =====================================================================
USE cicam_v3;

-- 1) Origen de cada suscripcion: PAGO (Mercado Pago) o PRUEBA (prueba gratuita de Premium).
ALTER TABLE suscripciones
    ADD COLUMN origen VARCHAR(10) NOT NULL DEFAULT 'PAGO'
        COMMENT 'PAGO = pago en Mercado Pago; PRUEBA = prueba gratuita de Premium (una por familiar)'
        AFTER fecha_fin;
ALTER TABLE suscripciones
    ADD CONSTRAINT ck_susc_origen CHECK (origen IN ('PAGO', 'PRUEBA'));

-- 2) Nuevos tipos de aviso automatico (cita 7 dias antes, resumen semanal y fin de la prueba).
ALTER TABLE recordatorios_enviados DROP CHECK ck_recordatorio_tipo;
ALTER TABLE recordatorios_enviados
    ADD CONSTRAINT ck_recordatorio_tipo
    CHECK (tipo IN ('CITA_7D', 'CITA_24H', 'CITA_2H', 'MEDICAMENTO', 'RESUMEN_SEMANAL', 'PRUEBA_FIN'));
