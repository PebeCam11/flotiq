using System.Security.Claims;
using Flotiq.Application.DTOs.Cliente;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class ClientesController : ControllerBase
{
    private readonly ClienteService _clienteService;

    public ClientesController(ClienteService clienteService)
    {
        _clienteService = clienteService;
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet]
    public async Task<IActionResult> ListarClientes(
        [FromQuery] string? estado,
        [FromQuery] int?    id,
        [FromQuery] string? empresa,
        [FromQuery] string? contacto,
        [FromQuery] int?    pagina,
        [FromQuery] int?    tamano,
        CancellationToken   ct)
    {
        var result = await _clienteService.ListarClientesAsync(estado, id, empresa, contacto, pagina, tamano, ct);

        if (result.Total == 0)
            return NoContent();

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPost]
    public async Task<IActionResult> CrearCliente(
        [FromBody] CrearClienteDto dto,
        CancellationToken ct)
    {
        dto.CreadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.CreadoPor == 0)
            return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _clienteService.CrearClienteAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idCliente:int}")]
    public async Task<IActionResult> EditarCliente(
        int idCliente,
        [FromBody] EditarClienteDto dto,
        CancellationToken ct)
    {
        if (idCliente <= 0)
            return BadRequest(new { exitoso = 0, mensaje = "El id del cliente no es válido." });

        dto.IdCliente      = idCliente;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.ActualizadoPor == 0)
            return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _clienteService.EditarClienteAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("{idCliente:int}/estado")]
    public async Task<IActionResult> ActualizarEstadoCliente(
        int idCliente,
        [FromBody] UpdEstadoClienteDto dto,
        CancellationToken ct)
    {
        if (idCliente <= 0)
            return BadRequest(new { exitoso = 0, mensaje = "El id del cliente no es válido." });

        dto.IdCliente      = idCliente;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.ActualizadoPor == 0)
            return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _clienteService.ActualizarEstadoClienteAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("{idCliente:int}/historial-estado")]
    public async Task<IActionResult> ListarHistorialEstado(int idCliente, CancellationToken ct)
    {
        if (idCliente <= 0)
            return BadRequest(new { exitoso = 0, mensaje = "El id del cliente no es válido." });

        return Ok(await _clienteService.ListarHistorialEstadoAsync(idCliente, ct));
    }
}
