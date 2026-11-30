using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Reserva;

public class ItemServicioDetalleDto
{
    [Required(ErrorMessage = "El tipo de ítem es obligatorio.")]
    [MaxLength(100, ErrorMessage = "El tipo de ítem no puede superar los 100 caracteres.")]
    public string Tipo        { get; set; } = string.Empty;

    [MaxLength(30, ErrorMessage = "El identificador no puede superar los 30 caracteres.")]
    public string Identificador{ get; set; } = string.Empty;

    [MaxLength(200, ErrorMessage = "La descripción no puede superar los 200 caracteres.")]
    public string Descripcion { get; set; } = string.Empty;

    [MaxLength(100, ErrorMessage = "La observación no puede superar los 100 caracteres.")]
    public string Observacion { get; set; } = string.Empty;
}

public class ConfirmarReservaDto
{
    public int                      IdTimerReserva { get; set; }
    public string                   Rol            { get; set; } = string.Empty;

    [Required(ErrorMessage = "La lista de ítems es obligatoria.")]
    public List<ItemServicioDetalleDto> Items      { get; set; } = [];
}
