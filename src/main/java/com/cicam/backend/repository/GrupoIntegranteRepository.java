package com.cicam.backend.repository;

import com.cicam.backend.model.*;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

public interface GrupoIntegranteRepository extends JpaRepository<GrupoIntegrante, GrupoIntegranteId> {
    @Query("select gi.grupo from GrupoIntegrante gi where gi.id.usuarioId = :usuarioId")
    List<Grupo> gruposDe(@Param("usuarioId") Long usuarioId);

    @Query("select gi from GrupoIntegrante gi join fetch gi.usuario where gi.id.grupoId = :grupoId")
    List<GrupoIntegrante> integrantes(@Param("grupoId") Long grupoId);

    @Query("select count(gi) from GrupoIntegrante gi where gi.id.grupoId = :grupoId")
    long contar(@Param("grupoId") Long grupoId);

    /** Integrantes del grupo sin contar al adulto mayor (que va aparte del límite del plan). */
    @Query("select count(gi) from GrupoIntegrante gi where gi.id.grupoId = :grupoId and gi.usuario.rol <> com.cicam.backend.model.Rol.ADULTO_MAYOR")
    long contarSinAdulto(@Param("grupoId") Long grupoId);

    @Query("select count(gi) from GrupoIntegrante gi where gi.id.grupoId = :grupoId and gi.id.usuarioId = :usuarioId")
    long contarIntegrante(@Param("grupoId") Long grupoId, @Param("usuarioId") Long usuarioId);

    default boolean esIntegrante(Long grupoId, Long usuarioId) {
        return contarIntegrante(grupoId, usuarioId) > 0;
    }

    @Query("select gi.usuario from GrupoIntegrante gi where gi.id.grupoId = :grupoId and gi.usuario.rol = :rol")
    List<Usuario> usuariosPorRol(@Param("grupoId") Long grupoId, @Param("rol") Rol rol);

    /** Cuántos grupos comparten dos usuarios (para decidir quién puede ver un perfil). */
    @Query("select count(a) from GrupoIntegrante a, GrupoIntegrante b "
            + "where a.id.grupoId = b.id.grupoId and a.id.usuarioId = :u1 and b.id.usuarioId = :u2")
    long gruposCompartidos(@Param("u1") Long u1, @Param("u2") Long u2);
}
