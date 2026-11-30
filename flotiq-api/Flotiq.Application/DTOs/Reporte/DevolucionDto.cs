using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Reporte;

/// <summary>El cliente solicita la devolución de un servicio pagado (sp_SolicitarDevolucion).</summary>
public class SolicitarDevolucionDto
{
    [Required(ErrorMessage = "Indique el motivo de la devolución.")]
    [MaxLength(250, ErrorMessage = "El motivo no puede superar los 250 caracteres.")]
    public string Motivo { get; set; } = string.Empty;

    // Se asignan en el controller desde el JWT
    public int  IdReserva { get; set; }
    public int? IdCliente { get; set; }
    public int  UsuarioId { get; set; }
}

/// <summary>El administrador aprueba o rechaza una devolución (sp_ResolverDevolucion).</summary>
public class ResolverDevolucionDto
{
    public bool Aprobar { get; set; }

    [MaxLength(250, ErrorMessage = "La observación no puede superar los 250 caracteres.")]
    public string? Observacion { get; set; }   // obligatoria al rechazar (lo valida el procedimiento)

    // Se asignan en el controller desde el JWT
    public int IdReserva { get; set; }
    public int UsuarioId { get; set; }
}
