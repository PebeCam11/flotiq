using System.Text.Json.Serialization;

namespace Flotiq.Application.DTOs.Operacion;

public class DisponibilidadUnidadDto
{
    [JsonIgnore]
    public TimeSpan Hora                    { get; set; }

    /// <summary>Hora formateada "HH:mm" para el frontend.</summary>
    public string   HoraStr                 => Hora.ToString(@"hh\:mm");

    public short    Capacidad               { get; set; }
    public int      CantidadReservas        { get; set; }
    public int      CantidadUnidades           { get; set; }
    public int      CantidadUnidadesDisponible { get; set; }
}
