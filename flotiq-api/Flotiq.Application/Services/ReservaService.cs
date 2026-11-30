using Flotiq.Application.DTOs.Reserva;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class ReservaService
{
    private readonly IReservaRepository        _reservaRepository;
    private readonly IFechaService             _fechaService;
    private readonly IConfiguracionRepository  _configuracionRepository;
    private readonly IClienteRepository        _clienteRepository;
    private readonly EmpresaService            _empresaService;

    public ReservaService(
        IReservaRepository       reservaRepository,
        IFechaService            fechaService,
        IConfiguracionRepository configuracionRepository,
        IClienteRepository       clienteRepository,
        EmpresaService           empresaService)
    {
        _reservaRepository       = reservaRepository;
        _fechaService            = fechaService;
        _configuracionRepository = configuracionRepository;
        _clienteRepository       = clienteRepository;
        _empresaService          = empresaService;
    }

    public async Task<IEnumerable<HorarioDto>> ListarHorariosAsync(DateOnly fecha, string rol, short capacidad, int idTipoUnidad, CancellationToken ct = default)
        => await _reservaRepository.ListarHorariosAsync(fecha, rol, capacidad, idTipoUnidad, ct);

    public async Task<IEnumerable<HorarioDto>> ListarHorariosReprogramacionAsync(DateOnly fecha, string rol, short capacidad, int idReserva, CancellationToken ct = default)
        => await _reservaRepository.ListarHorariosReprogramacionAsync(fecha, rol, capacidad, idReserva, ct);

    public async Task<ValidarHorarioResultDto> ValidarHorarioAsync(CrearReservaDto dto, CancellationToken ct = default)
    {
        if (dto.Rol == "CLIENTE")
        {
            var parametro = await _configuracionRepository.ObtenerParametroOperativoAsync(ct);
            if (parametro is not null && !parametro.ReservaClienteOn)
                return new ValidarHorarioResultDto
                {
                    Exitoso = 0,
                    Mensaje = "Las reservas online están temporalmente suspendidas."
                };

            // Un cliente no decide su tarifa ni su temporizador: se toman del servidor
            var cliente = (await _clienteRepository.ListarClientesAsync("ACTIVO", dto.IdCliente, null, null, 1, 1, ct)).Datos.FirstOrDefault();
            if (cliente is null)
                return new ValidarHorarioResultDto { Exitoso = 0, Mensaje = "El cliente no existe o no está activo." };

            var global = await _configuracionRepository.ObtenerTarifarioGlobalAsync(ct);
            dto.CostoBase = cliente.TarifaBase > 0 ? cliente.TarifaBase : global?.TarifaBase ?? 0;
            dto.CostoKm   = cliente.TarifaKm   > 0 ? cliente.TarifaKm   : global?.TarifaKm   ?? 0;
            if (parametro is not null && parametro.TimerCliente > 0)
                dto.TimerExpiracion = (short)parametro.TimerCliente;
        }

        var empresa = await _empresaService.ObtenerConfiguracionAsync(ct);
        if (empresa.Modulos.TryGetValue("tarifaPorKm", out var porKm) && !porKm)
            dto.CostoKm = 0;

        dto.FechaCreacion = await _fechaService.AhoraAsync();
        return await _reservaRepository.ValidarHorarioAsync(dto, ct);
    }

    public async Task<ValidarHorarioResultDto> CrearReservaAsync(ConfirmarReservaDto dto, CancellationToken ct = default)
    {
        if (dto.Rol == "CLIENTE")
        {
            var parametro = await _configuracionRepository.ObtenerParametroOperativoAsync(ct);
            if (parametro is not null && !parametro.ReservaClienteOn)
                return new ValidarHorarioResultDto
                {
                    Exitoso = 0,
                    Mensaje = "Las reservas online están temporalmente suspendidas."
                };
        }

        return await _reservaRepository.CrearReservaAsync(dto, ct);
    }

    public async Task<ValidarHorarioResultDto> EliminarTimerAsync(int idTimer, CancellationToken ct = default)
        => await _reservaRepository.EliminarTimerAsync(idTimer, ct);
}
