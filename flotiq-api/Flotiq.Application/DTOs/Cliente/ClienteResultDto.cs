namespace Flotiq.Application.DTOs.Cliente;

public class ClienteResultDto
{
    public int    Exitoso { get; set; }
    public string Mensaje { get; set; } = string.Empty;
    public int    IdNuevo { get; set; }
}
