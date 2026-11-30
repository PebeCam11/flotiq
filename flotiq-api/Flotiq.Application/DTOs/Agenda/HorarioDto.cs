namespace Flotiq.Application.DTOs.Agenda;

public class HorarioDto
{
    public int    Id         { get; set; }
    public short  NroDia     { get; set; }
    public string NombreDia  { get; set; } = string.Empty;
    public string Estado     { get; set; } = string.Empty;
    public string HoraInicio { get; set; } = string.Empty;
    public string HoraFinal  { get; set; } = string.Empty;
}
