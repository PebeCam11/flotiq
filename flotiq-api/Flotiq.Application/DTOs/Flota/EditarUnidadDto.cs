using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Flotiq.Application.DTOs.Flota;

public class EditarUnidadDto
{
    public int      IdUnidad         { get; set; }  // se asigna en el controller desde la ruta

    [Required(ErrorMessage = "El código de la unidad es obligatorio.")]
    [MaxLength(20, ErrorMessage = "El código no puede superar los 20 caracteres.")]
    public string   Codigo          { get; set; } = string.Empty;

    [Required(ErrorMessage = "La marca es obligatoria.")]
    [MaxLength(50, ErrorMessage = "La marca no puede superar los 50 caracteres.")]
    public string   Marca          { get; set; } = string.Empty;

    [Required(ErrorMessage = "El modelo es obligatorio.")]
    [MaxLength(50, ErrorMessage = "El modelo no puede superar los 50 caracteres.")]
    public string   Modelo         { get; set; } = string.Empty;
    [JsonPropertyName("anioFabricacion")]
    public short    AnioFabricacion { get; set; }
    [Range(1, short.MaxValue, ErrorMessage = "La capacidad debe ser mayor o igual a 1.")]
    public short    Capacidad      { get; set; }
    public DateOnly FecVenDocumento      { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Debe seleccionar el tipo de unidad.")]
    public int      IdTipoUnidad    { get; set; }

    /// <summary>Valores de los campos personalizados definidos en el tipo de unidad.</summary>
    public Dictionary<string, JsonElement> Atributos { get; set; } = [];
    public int      ActualizadoPor { get; set; }  // se asigna desde el JWT en el controller
}
