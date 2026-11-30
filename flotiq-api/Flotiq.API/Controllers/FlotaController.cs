using System.Security.Claims;
using Flotiq.Application.DTOs.Flota;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class FlotaController : ControllerBase
{
    private readonly FlotaService _flotaService;

    public FlotaController(FlotaService flotaService)
    {
        _flotaService = flotaService;
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("largo")]
    [HttpGet]
    public async Task<IActionResult> ListarUnidades(
        [FromQuery] string? estado,
        [FromQuery] string? estadoOperacion,
        [FromQuery] int?    id,
        [FromQuery] string? codigo,
        [FromQuery] string? marca,
        [FromQuery] string? modelo,
        [FromQuery] int?    pagina,
        [FromQuery] int?    tamano,
        [FromQuery] int?    idTipoUnidad,
        CancellationToken   ct)
    {
        var result = await _flotaService.ListarUnidadesAsync(estado, estadoOperacion, id, codigo, marca, modelo, pagina, tamano, idTipoUnidad, ct);

        if (result.Total == 0) 
            return NoContent();
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPost]
    public async Task<IActionResult> CrearUnidad(
        [FromBody] CrearUnidadDto dto,
        CancellationToken ct)
    {
        dto.CreadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.CreadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _flotaService.CrearUnidadAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idUnidad:int}")]
    public async Task<IActionResult> EditarUnidad(
        int idUnidad,
        [FromBody] EditarUnidadDto dto,
        CancellationToken ct)
    {
        if (idUnidad <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id de la unidad no es válido." });
        dto.IdUnidad         = idUnidad;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _flotaService.EditarUnidadAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("{idUnidad:int}/bitacora")]
    public async Task<IActionResult> ListarBitaMant(int idUnidad, CancellationToken ct)
    {
        var registros = await _flotaService.ListarBitaMantAsync(idUnidad, ct);
        return Ok(registros);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("{idUnidad:int}/reservas-a-liberar")]
    public async Task<IActionResult> ListarReservasALiberar(int idUnidad, CancellationToken ct)
    {
        var reservas = await _flotaService.ListarReservasALiberarAsync(idUnidad, ct);
        return Ok(reservas);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idUnidad:int}/taller")]
    public async Task<IActionResult> IngresoTaller(
        int idUnidad,
        [FromBody] IngresoTallerDto dto,
        CancellationToken ct)
    {
        if (idUnidad <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id de la unidad no es válido." });
        dto.IdUnidad         = idUnidad;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _flotaService.IngresoTallerAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idUnidad:int}/operativa")]
    public async Task<IActionResult> RetornoOperativa(
        int idUnidad,
        [FromBody] RetornoOperativaDto dto,
        CancellationToken ct)
    {
        if (idUnidad <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id de la unidad no es válido." });
        dto.IdUnidad         = idUnidad;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _flotaService.RetornoOperativaAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("{idUnidad:int}/estado")]
    public async Task<IActionResult> ActualizarEstado(
        int idUnidad,
        [FromBody] UpdEstadoUnidadDto dto,
        CancellationToken ct)
    {
        if (idUnidad <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id de la unidad no es válido." });
        dto.IdUnidad         = idUnidad;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.ActualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _flotaService.ActualizarEstadoAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }
}
