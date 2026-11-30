namespace Flotiq.Application.DTOs.Flota;

public class DarDeBajaUnidadDto
{
    public int IdUnidad         { get; set; }  // from route
    public int ActualizadoPor { get; set; }  // set from JWT in controller
}
