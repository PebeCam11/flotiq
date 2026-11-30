using System.Data;
using System.Text.Json;
using Flotiq.Application.DTOs.Empresa;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class EmpresaRepository : IEmpresaRepository
{
    private readonly DbConnectionFactory _db;

    public EmpresaRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<ConfiguracionEmpresaDto?> ObtenerConfiguracionAsync(CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        return await conn.QueryFirstOrDefaultAsync<ConfiguracionEmpresaDto>(new CommandDefinition(
            "SELECT * FROM fn_ConfiguracionEmpresa()",
            commandType: CommandType.Text,
            cancellationToken: ct
        ));
    }

    public async Task<EmpresaResultDto> ActualizarConfiguracionAsync(int id, UpdConfiguracionEmpresaDto dto, int actualizadoPor, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_Id",                   id,                                       DbType.Int32);
            p.Add("_Vertical",             dto.Vertical,                             DbType.String);
            p.Add("_NombreComercial",      dto.NombreComercial,                      DbType.String);
            p.Add("_RazonSocial",          dto.RazonSocial,                          DbType.String);
            p.Add("_IdentificacionFiscal", dto.IdentificacionFiscal,                 DbType.String);
            p.Add("_Eslogan",              dto.Eslogan,                              DbType.String);
            p.Add("_LogoUrl",              dto.LogoUrl,                              DbType.String);
            p.Add("_ColorPrimario",        dto.ColorPrimario,                        DbType.String);
            p.Add("_ColorSecundario",      dto.ColorSecundario,                      DbType.String);
            p.Add("_ColorAcento",          dto.ColorAcento,                          DbType.String);
            p.Add("_ColorTextoPrimario",   dto.ColorTextoPrimario,                   DbType.String);
            p.Add("_ColorTextoSecundario", dto.ColorTextoSecundario,                 DbType.String);
            p.Add("_Moneda",               dto.Moneda,                               DbType.String);
            p.Add("_SimboloMoneda",        dto.SimboloMoneda,                        DbType.String);
            p.Add("_Locale",               dto.Locale,                               DbType.String);
            p.Add("_PaisMapa",             dto.PaisMapa,                             DbType.String);
            p.Add("_CobroPorCapacidad",    dto.CobroPorCapacidad,                    DbType.Boolean);
            p.Add("_Terminologia",         JsonSerializer.Serialize(dto.Terminologia), DbType.String);
            p.Add("_Modulos",              JsonSerializer.Serialize(dto.Modulos),      DbType.String);
            p.Add("_TiposItem",            JsonSerializer.Serialize(dto.TiposItem),    DbType.String);
            p.Add("_ActualizadoPor",       actualizadoPor,                           DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                """
                CALL sp_UpdConfiguracionEmpresa(
                    @_Id, @_Vertical, @_NombreComercial, @_RazonSocial, @_IdentificacionFiscal, @_Eslogan, @_LogoUrl,
                    @_ColorPrimario, @_ColorSecundario, @_ColorAcento, @_ColorTextoPrimario, @_ColorTextoSecundario, @_Moneda, @_SimboloMoneda, @_Locale, @_PaisMapa,
                    @_CobroPorCapacidad, @_Terminologia::jsonb, @_Modulos::jsonb, @_TiposItem::jsonb,
                    @_ActualizadoPor, @_Exitoso, @_Mensaje)
                """,
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new EmpresaResultDto { Exitoso = p.Get<int>("_Exitoso"), Mensaje = p.Get<string>("_Mensaje"), IdNuevo = id };
        }
        catch (OperationCanceledException)
        {
            return new EmpresaResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new EmpresaResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }
}
