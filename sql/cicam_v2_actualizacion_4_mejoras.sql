-- Ejecutar UNA VEZ antes de iniciar el backend actualizado.
ALTER TABLE usuarios ADD COLUMN dni VARCHAR(8) NULL UNIQUE;
ALTER TABLE medicamentos ADD COLUMN foto LONGTEXT NULL;
ALTER TABLE citas ADD COLUMN foto LONGTEXT NULL, ADD COLUMN especialidad VARCHAR(120) NULL,
    ADD COLUMN medico VARCHAR(150) NULL, ADD COLUMN indicaciones VARCHAR(1000) NULL;
-- Los grupos con adulto mayor no se eliminan para evitar borrar datos médicos e historial.
