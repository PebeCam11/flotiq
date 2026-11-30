namespace Flotiq.Application.DTOs.Reserva;

public class ReservaDto
{
    public int       Id               { get; set; }
    public string    DireccionOrigen  { get; set; } = string.Empty;
    public string    CoordLatOrigen   { get; set; } = string.Empty;
    public string    CoordLonOrigen   { get; set; } = string.Empty;
    public string    DireccionDestino { get; set; } = string.Empty;
    public string    CoordLatDestino  { get; set; } = string.Empty;
    public string    CoordLonDestino  { get; set; } = string.Empty;
    public short     CapacidadRequerida    { get; set; }
    public string    FechaServicio    { get; set; } = string.Empty;
    public string    HoraInicio       { get; set; } = string.Empty;
    public string    HoraFin          { get; set; } = string.Empty;
    public int       NroBloques       { get; set; }
    public decimal   DistanciaKm      { get; set; }
    public int       TiempoEstimado   { get; set; }
    public int       TiempoManiobra   { get; set; }
    public int       TiempoRetorno    { get; set; }
    public string    EstadoOperacion  { get; set; } = string.Empty;
    public string    Estado           { get; set; } = string.Empty;
    public string?   NombreCliente        { get; set; }
    public string?   Empresa          {get; set;} = string.Empty;
    public string?   UnidadAsignada         { get; set; }
    public string?   OperadorAsignado     { get; set; }
    public List<ItemServicioDto> Items { get; set; } = new();
    public string    FechaHoraFormateada  { get; set; } = string.Empty;
    public int       CantidadItems    { get; set; }
    public string    EstadoAdministrativo     { get; set; } = string.Empty;
    public decimal   Costo                    { get; set; }
    public string?   NombreCompletoOperador   { get; set; }
    public string?   CodigoUnidad                { get; set; }
    public decimal   CostoKm                  { get; set; }
    public decimal   CostoBase                { get; set; }
    public string? MotivoCancelacion { get; set; }
    public int       IdTipoUnidad             { get; set; }
    public string?   TipoUnidad               { get; set; }
}
