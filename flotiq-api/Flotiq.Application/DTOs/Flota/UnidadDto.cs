using System.Text.Json;
using System.Text.Json.Serialization;

namespace Flotiq.Application.DTOs.Flota;

public class UnidadDto
{
    public int     Id              { get; set; }
    public string  Codigo           { get; set; } = string.Empty;
    public string  Marca           { get; set; } = string.Empty;
    public string  Modelo          { get; set; } = string.Empty;
    [JsonPropertyName("anioFabricacion")]
    public short   AnioFabricacion  { get; set; }
    public short   Capacidad       { get; set; }
    public string? FecVenDocumento       { get; set; }
    public string  EstadoOperacion { get; set; } = string.Empty;
    public string  Estado          { get; set; } = string.Empty;
    public int     IdTipoUnidad    { get; set; }
    public string  TipoUnidad      { get; set; } = string.Empty;
    public string  UnidadCapacidad { get; set; } = string.Empty;
    public Dictionary<string, JsonElement> Atributos { get; set; } = [];
}
