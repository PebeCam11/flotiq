using System.Security.Claims;
using Flotiq.Application.DTOs.Reserva;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class ReservasController : ControllerBase
{
    private readonly ReservaService _reservaService;

    public ReservasController(ReservaService reservaService)
    {
        _reservaService = reservaService;
    }

    [Authorize(Roles = "CLIENTE,ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("largo")]
    [HttpGet("horarios")]
    public async Task<IActionResult> ListarHorarios(
        [FromQuery] DateOnly  fecha,
        [FromQuery] string    rol,
        [FromQuery] short     capacidad,
        [FromQuery] int       idTipoUnidad,
        CancellationToken     ct)
    {
        if (idTipoUnidad <= 0) return BadRequest(new { exitoso = 0, mensaje = "Debe indicar el tipo de unidad." });
        rol = User.FindFirstValue(ClaimTypes.Role) ?? "";  // el rol sale del token, no de la consulta
        var horarios = await _reservaService.ListarHorariosAsync(fecha, rol, capacidad, idTipoUnidad, ct);

        if (!horarios.Any())
            return NoContent();

        return Ok(horarios);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("largo")]
    [HttpGet("horarios-reprogramacion")]
    public async Task<IActionResult> ListarHorariosReprogramacion(
        [FromQuery] DateOnly  fecha,
        [FromQuery] string    rol,
        [FromQuery] short     capacidad,
        [FromQuery] int       idReserva,
        CancellationToken     ct)
    {
        var horarios = await _reservaService.ListarHorariosReprogramacionAsync(fecha, rol, capacidad, idReserva, ct);

        if (!horarios.Any())
            return NoContent();

        return Ok(horarios);
    }

    [Authorize(Roles = "CLIENTE,ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("largo")]
    [HttpPost("validar-horario")]
    public async Task<IActionResult> ValidarHorario([FromBody] CrearReservaDto dto, CancellationToken ct)
    {
        dto.CreadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        dto.Rol       = User.FindFirstValue(ClaimTypes.Role) ?? "";
        if (dto.CreadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        if (dto.Rol == "CLIENTE")
        {
            // Un cliente solo puede reservar a su nombre
            if (!int.TryParse(User.FindFirstValue("IdCliente"), out var idCliente)) return Forbid();
            dto.IdCliente = idCliente;
        }
        if (dto.IdCliente <= 0) return BadRequest(new   { exitoso = 0, mensaje = "El id del cliente no es válido." });
        var result = await _reservaService.ValidarHorarioAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "CLIENTE,ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("largo")]
    [HttpPost("crear-reserva")]
    public async Task<IActionResult> CrearReserva([FromBody] ConfirmarReservaDto dto, CancellationToken ct)
    {
        dto.Rol = User.FindFirstValue(ClaimTypes.Role) ?? "";
        if (dto.IdTimerReserva <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id del timer de reserva no es válido." });
        var result = await _reservaService.CrearReservaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "CLIENTE,ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpDelete("timer/{id}")]
    public async Task<IActionResult> EliminarTimer(int id, CancellationToken ct)
    {
        if (id <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id del timer no es válido." });
        var result = await _reservaService.EliminarTimerAsync(id, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return NoContent();
    }
}
