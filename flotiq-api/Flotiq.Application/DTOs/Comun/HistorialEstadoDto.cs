namespace Flotiq.Application.DTOs.Comun;

/// <summary>Registro del historial de activaciones / desactivaciones (fn_ListHistorialEstado).</summary>
public class HistorialEstadoDto
{
    public int      Id         { get; set; }
    public string   Estado     { get; set; } = string.Empty;
    public string?  Motivo     { get; set; }
    public DateTime Fecha      { get; set; }
    public string   Usuario    { get; set; } = string.Empty;
    public bool     EsRegistro { get; set; }   // true = alta en el sistema (no es un cambio de estado)
}
