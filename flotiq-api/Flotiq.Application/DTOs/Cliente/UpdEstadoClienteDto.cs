using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Cliente;

public class UpdEstadoClienteDto
{
    public int IdCliente { get; set; }

    [Required(ErrorMessage = "El nuevo estado es obligatorio.")]
    [RegularExpression("^(ACTIVO|INACTIVO)$",
        ErrorMessage = "El estado debe ser ACTIVO o INACTIVO.")]
    public string NuevoEstado { get; set; } = string.Empty;

    [MaxLength(250, ErrorMessage = "El motivo no puede superar los 250 caracteres.")]
    public string? Motivo { get; set; }   // opcional; vacío = "Sin especificar"

    public int ActualizadoPor { get; set; }
}
