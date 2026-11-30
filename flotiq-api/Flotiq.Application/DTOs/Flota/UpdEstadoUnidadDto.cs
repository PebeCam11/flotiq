using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Flota;

public class UpdEstadoUnidadDto
{
    public int    IdUnidad         { get; set; }  // from route

    [Required(ErrorMessage = "El nuevo estado es obligatorio.")]
    [RegularExpression("^(ACTIVO|INACTIVO)$", ErrorMessage = "El estado debe ser ACTIVO o INACTIVO.")]
    public string NuevoEstado    { get; set; } = string.Empty;

    public int    ActualizadoPor { get; set; }  // set from JWT in controller
}
