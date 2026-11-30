using System.Security.Claims;
using Flotiq.Application.DTOs.Operacion;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class OperacionesController : ControllerBase
{
    private readonly OperacionService _operacionService;

    public OperacionesController(OperacionService operacionService)
    {
        _operacionService = operacionService;
    }

    [Authorize(Roles = "CLIENTE,ADMINISTRADOR,OPERADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("largo")]
    [HttpGet]
    public async Task<IActionResult> ListarReservas(
        [FromQuery] string?   estadoOperacion,
        [FromQuery] int?      id,
        [FromQuery] DateOnly? fechaInicio,
        [FromQuery] DateOnly? fechaFin,
        [FromQuery] int?      idOperador,
        [FromQuery] int?      idUnidad,
        [FromQuery] string?   estadoAdministrativo,
        [FromQuery] int?      pagina,
        [FromQuery] int?      tamano,
        [FromQuery] string?   direccion,
        [FromQuery] string?   nombreOperador,
        [FromQuery] string?   codigoUnidad,
        [FromQuery] string?   nombreCliente,
        CancellationToken     ct)
    {
        int? idCliente = null;
        if (User.IsInRole("CLIENTE"))
        {
            // Un cliente solo puede consultar sus propios servicios
            if (!int.TryParse(User.FindFirstValue("IdCliente"), out var parsed))
                return Forbid();
            idCliente = parsed;
        }

        // Un operador solo puede consultar sus propios servicios
        if (User.IsInRole("OPERADOR"))
        {
            if (!int.TryParse(User.FindFirstValue("IdOperador"), out var propio))
                return Forbid();
            idOperador = propio;
        }

        var result = await _operacionService.ListarReservasAsync(estadoOperacion, id, fechaInicio, fechaFin, idOperador, idUnidad, estadoAdministrativo, idCliente, pagina, tamano, direccion, nombreOperador, codigoUnidad, nombreCliente, ct);
        if (result.Total == 0)
            return NoContent();
        return Ok(result);
    }

    [Authorize(Roles = "OPERADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("iniciar")]
    public async Task<IActionResult> IniciarReserva([FromBody] IniciarReservaDto dto, CancellationToken ct)
    {
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.IdReserva    <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id de la reserva no es válido." });
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        if (!await EsServicioDelOperadorAsync(dto.IdReserva, ct))
            return StatusCode(StatusCodes.Status403Forbidden, new { exitoso = 0, mensaje = "El servicio no está asignado a usted." });
        var result = await _operacionService.IniciarReservaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "OPERADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("finalizar")]
    public async Task<IActionResult> FinalizarReserva([FromBody] FinalizarReservaDto dto, CancellationToken ct)
    {
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.IdReserva    <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id de la reserva no es válido." });
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        if (!await EsServicioDelOperadorAsync(dto.IdReserva, ct))
            return StatusCode(StatusCodes.Status403Forbidden, new { exitoso = 0, mensaje = "El servicio no está asignado a usted." });
        var result = await _operacionService.FinalizarReservaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("cancelar")]
    public async Task<IActionResult> CancelarReserva([FromBody] CancelarServicioDto dto, CancellationToken ct)
    {
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.Id           <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id de la reserva no es válido." });
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        var result = await _operacionService.CancelarReservaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("largo")]
    [HttpGet("sugerencias")]
    public async Task<IActionResult> SugerirAsignacion([FromQuery] int idReserva, CancellationToken ct)
    {
        var sugerencias = await _operacionService.SugerirAsignacionAsync(idReserva, ct);
        return Ok(sugerencias);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("asignar")]
    public async Task<IActionResult> AsignarServicio([FromBody] AsignarServicioDto dto, CancellationToken ct)
    {
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.IdReserva    <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id de la reserva no es válido." });
        if (dto.IdUnidad       <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id de la unidad no es válido." });
        if (dto.IdOperador   <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id del operador no es válido." });
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        var result = await _operacionService.AsignarReservaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("reprogramar")]
    public async Task<IActionResult> ReprogramarReserva([FromBody] ReprogramarServicioDto dto, CancellationToken ct)
    {
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        dto.Rol            = User.FindFirstValue(ClaimTypes.Role) ?? "ADMINISTRADOR";
        if (dto.IdReserva    <= 0) return BadRequest(new  { exitoso = 0, mensaje = "El id de la reserva no es válido." });
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        var result = await _operacionService.ReprogramarReservaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("capacidades-unidades")]
    public async Task<IActionResult> ListarCapacidadesUnidades([FromQuery] int? idTipoUnidad, CancellationToken ct)
    {
        var data = await _operacionService.ListarCapacidadesUnidadesAsync(idTipoUnidad, ct);
        return Ok(data);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("disponibilidad-unidades")]
    public async Task<IActionResult> ObtenerDisponibilidadUnidades(
        [FromQuery] DateOnly  fechaServicio,
        [FromQuery] short?    capacidad,
        [FromQuery] int?      idTipoUnidad,
        CancellationToken     ct)
    {
        var data = await _operacionService.ObtenerDisponibilidadUnidadesAsync(fechaServicio, capacidad, idTipoUnidad, ct);
        return Ok(data);
    }

    private async Task<bool> EsServicioDelOperadorAsync(int idReserva, CancellationToken ct)
    {
        if (!int.TryParse(User.FindFirstValue("IdOperador"), out var idOperador))
            return false;

        var result = await _operacionService.ListarReservasAsync(
            null, idReserva, null, null, idOperador, null, null, null, 1, 1, null, null, null, null, ct);
        return result.Total > 0;
    }
}
