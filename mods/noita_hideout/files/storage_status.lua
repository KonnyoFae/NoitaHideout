-- A presentation-only view of the store's cached observations.
local M={}
function M.describe(health,lang)
    if not health or health.state=="unobserved" then return end
    local function tr(zh,en) return lang=="zh" and zh or en end
    local detail={}
    local used=(health.payload_bytes or 0)+(health.reserve_bytes or 0)
    local maximum=health.max_bytes or 1024*1024
    local ratio=maximum>0 and used/maximum or 0
    local result={attention=false}
    if health.state=="error" then
        result.attention=true
        result.title=tr("存档需要检查","Save needs attention")
        detail[#detail+1]=tr("请保留当前存档，检查错误提示或恢复完整备份。","Keep the current save and check the error message or restore a complete backup.")
    elseif health.marker=="warning" then
        result.attention=true
        result.title=tr("存档保护标记待确认","Save protection marker pending")
        detail[#detail+1]=tr("已提交的数据保留。保护标记将在下次读取或保存时重试。","Committed data is retained. The protection marker will be retried on the next load or save.")
    elseif ratio>=0.8 then
        result.attention=true
        result.title=tr("个人档案空间偏紧","Personal save is nearing capacity")
        detail[#detail+1]=tr("可取出仓库物品腾出空间；接近上限时先备份存档。","Withdraw stored items to free space; back up the save as it approaches the limit.")
    else
        result.title=tr("最近一次存档检查通过","Latest save check passed")
    end
    if health.payload_bytes~=nil then
        detail[#detail+1]=tr("已用 %.1f / %.0f KiB（含待结算预留）","Used %.1f / %.0f KiB (including pending transaction reserve)"):format(used/1024,maximum/1024)
    end
    detail[#detail+1]=tr("检查不代表已写入硬盘。正常保存退出后，可用外部工具备份完整存档。","A check does not confirm a disk flush. Save and quit normally before backing up the complete save with the external tool.")
    result.detail=table.concat(detail,"\n")
    return result
end
return M
