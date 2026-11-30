namespace Flotiq.Application.DTOs.Configuracion;

public class TarifaDto
{
    public int     Id         { get; set; }
    public decimal TarifaBase { get; set; }
    public decimal TarifaKm   { get; set; }
    public string  Estado     { get; set; } = string.Empty;
}
