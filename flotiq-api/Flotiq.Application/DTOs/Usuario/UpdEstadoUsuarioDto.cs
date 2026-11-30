using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Usuario;

public class UpdEstadoUsuarioDto
{
    public int IdUsuario { get; set; }

    [Required(ErrorMessage = "El nuevo estado es obligatorio.")]
    [RegularExpression("^(ACTIVO|INACTIVO)$",
        ErrorMessage = "El estado debe ser ACTIVO o INACTIVO.")]
    public string NuevoEstado { get; set; } = string.Empty;

    public int ActualizadoPor { get; set; }
}
