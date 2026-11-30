namespace Flotiq.Application.DTOs.Reporte;

public class ReporteDto
{
    public int      Id                   { get; set; }
    public string   Cliente              { get; set; } = string.Empty;
    public decimal  Costo                { get; set; }
    public string   Origen               { get; set; } = string.Empty;
    public string   Destino              { get; set; } = string.Empty;
    public decimal  DistanciaKm          { get; set; }
    public string   Fecha                { get; set; } = string.Empty;
    public string   Hora                 { get; set; } = string.Empty;
    public int      TiempoMin            { get; set; }
    public int      Bloques              { get; set; }
    public int      CapacidadRequerida        { get; set; }
    public string?  Operador             { get; set; }
    public string?  CodigoUnidad               { get; set; }
    public string   Estado               { get; set; } = string.Empty;
    public string   EstadoAdministrativo { get; set; } = string.Empty;
    public string   FechaCompleta        { get; set; } = string.Empty;
    public string   FechaCorta           { get; set; } = string.Empty;
    public string   UnidadDetalle        { get; set; } = string.Empty;
    public string?  MotivoCancelacion    { get; set; }
    public string?  CanceladoPor         { get; set; }
    public string?  FechaPago            { get; set; }   // dd/MM/yyyy HH:mm
    public string?  ReferenciaPago       { get; set; }
    public string?  PagoRegistradoPor    { get; set; }
    public string?  RolPago              { get; set; }   // CLIENTE | ADMINISTRADOR
    public string?  EstadoDevolucion          { get; set; }   // SOLICITADA | APROBADA | RECHAZADA
    public string?  MotivoDevolucion          { get; set; }
    public string?  FechaSolicitudDevolucion  { get; set; }   // dd/MM/yyyy HH:mm
    public string?  ObservacionDevolucion     { get; set; }
    public string?  FechaResolucionDevolucion { get; set; }   // dd/MM/yyyy HH:mm
}
