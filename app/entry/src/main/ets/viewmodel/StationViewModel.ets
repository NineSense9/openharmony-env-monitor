import { TelemetryData, EventLogItem, AlertItem } from '../model/TelemetryModel';
import { HttpUtil } from '../common/HttpUtil';
import { Constants } from '../common/Constants';

/**
 * 空间站掌上测控状态管理 ViewModel
 */
export class StationViewModel {
  public telemetry: TelemetryData = new TelemetryData();
  public isConnected: boolean = false;
  public isCached: boolean = false;
  public isLedOn: boolean = false;
  public lastSyncTime: string = '--:--:--';
  public currentTimeStr: string = '00:00:00';
  public eventLogs: EventLogItem[] = [];
  public tempHistory: number[] = [28.0, 28.2, 28.5, 29.0, 28.8, 29.1, 29.3, 29.1];
  public humiHistory: number[] = [52.0, 51.8, 52.5, 53.0, 52.2, 51.9, 52.0, 52.0];
  private timerId: number = -1;
  private logSeq: number = 1;

  // 状态跳变追踪游标
  private prevAlarmActive: boolean = false;
  private prevLastKey: string = 'NONE';
  private prevFanSpeed: number = -1;
  private hasInitializedState: boolean = false;

  constructor() {
    this.addLog('掌上测控系统初始化就绪', 'info');
  }

  public startPolling(callback: () => void) {
    this.pollOnce(callback);
    this.syncRecentAlerts();
    this.timerId = setInterval(() => {
      this.updateClock();
      this.pollOnce(callback);
    }, Constants.POLL_INTERVAL_MS);
  }

  public stopPolling() {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private updateClock() {
    const now = new Date();
    const hh = String(now.getHours()).padStart(2, '0');
    const mm = String(now.getMinutes()).padStart(2, '0');
    const ss = String(now.getSeconds()).padStart(2, '0');
    this.currentTimeStr = `${hh}:${mm}:${ss}`;
  }

  /**
   * 同步云端最近的历史告警摘要
   */
  private async syncRecentAlerts() {
    try {
      const alerts: AlertItem[] | null = await HttpUtil.fetchRecentAlerts(5);
      if (alerts && alerts.length > 0) {
        for (let i = alerts.length - 1; i >= 0; i--) {
          const a: AlertItem = alerts[i];
          let ts: string = '';
          if (a.created_at) {
            ts = a.created_at.includes('T') ? a.created_at.split('T')[1].substring(0, 8) : a.created_at.substring(11, 19);
          }
          this.addLog(`[云端] ${a.message || '环境越限告警'}`, 'alarm', ts);
        }
      }
    } catch (e) {
      // 忽略云端历史告警同步异常
    }
  }

  /**
   * 格式化告警诱因摘要
   */
  private formatAlarmReason(data: TelemetryData): string {
    const reasons: string[] = [];
    if (data.temperature > Constants.THRESHOLD_TEMP_HIGH) {
      reasons.push(`舱温偏高 ${data.temperature.toFixed(1)}℃`);
    } else if (data.temperature < Constants.THRESHOLD_TEMP_LOW) {
      reasons.push(`舱温偏低 ${data.temperature.toFixed(1)}℃`);
    }
    if (data.humidity > Constants.THRESHOLD_HUMI_HIGH) {
      reasons.push(`舱湿偏高 ${data.humidity.toFixed(1)}%`);
    } else if (data.humidity < Constants.THRESHOLD_HUMI_LOW) {
      reasons.push(`舱湿偏低 ${data.humidity.toFixed(1)}%`);
    }
    if (data.lux < Constants.THRESHOLD_LUX_LOW) {
      reasons.push(`光照过暗 ${Math.round(data.lux)}lx`);
    }
    if (data.gas_ppm > Constants.THRESHOLD_GAS) {
      reasons.push(`气体偏高 ${data.gas_ppm.toFixed(1)}ppm`);
    }
    if (reasons.length === 0 && data.alarm_on) {
      reasons.push(`声光告警激活 T:${data.temperature.toFixed(1)}℃ Gas:${data.gas_ppm.toFixed(1)}ppm`);
    }
    return reasons.length > 0 ? reasons.join(' | ') : `T:${data.temperature.toFixed(1)}℃ Gas:${data.gas_ppm.toFixed(1)}ppm`;
  }

  private async pollOnce(callback: () => void) {
    const data = await HttpUtil.fetchLatestTelemetry();
    if (data && data.temperature !== undefined) {
      this.telemetry = data;
      this.isConnected = true;
      if (data.led_on !== undefined) {
        this.isLedOn = Boolean(data.led_on);
      }

      // 检查创建时间戳与当前系统时间差，判定硬件是否在线
      let isOnline = true;
      if (data.created_at) {
        let createdTime: number;
        if (data.created_at.endsWith('Z') || /[+-]\d{2}:\d{2}$/.test(data.created_at)) {
          createdTime = new Date(data.created_at).getTime();
        } else {
          createdTime = new Date(data.created_at + 'Z').getTime();
        }
        const now = new Date();
        const diffSec = !isNaN(createdTime) ? Math.abs((now.getTime() - createdTime) / 1000) : 999;
        this.isCached = diffSec > Constants.OFFLINE_TIMEOUT_SEC;
        isOnline = !this.isCached;

        if (!isNaN(createdTime)) {
          const createdDate = new Date(createdTime);
          const hh = String(createdDate.getHours()).padStart(2, '0');
          const mm = String(createdDate.getMinutes()).padStart(2, '0');
          const ss = String(createdDate.getSeconds()).padStart(2, '0');
          this.lastSyncTime = `${hh}:${mm}:${ss}`;
        }
      } else {
        this.isCached = false;
      }

      // 记录走势队列 (保持最新 12 点)
      this.tempHistory.push(data.temperature);
      if (this.tempHistory.length > 12) this.tempHistory.shift();

      this.humiHistory.push(data.humidity);
      if (this.humiHistory.length > 12) this.humiHistory.shift();

      // ================= 1. 舱内环境越限与恢复流水检测 =================
      const isAlarmActive = Boolean(data.alarm_on) ||
        (data.temperature > Constants.THRESHOLD_TEMP_HIGH || data.temperature < Constants.THRESHOLD_TEMP_LOW) ||
        (data.humidity > Constants.THRESHOLD_HUMI_HIGH || data.humidity < Constants.THRESHOLD_HUMI_LOW) ||
        (data.lux < Constants.THRESHOLD_LUX_LOW) ||
        (data.gas_ppm > Constants.THRESHOLD_GAS);

      if (!this.hasInitializedState) {
        // 首次连接：若处于告警状态，立即补记告警事件
        if (isOnline && isAlarmActive) {
          const reasonStr = this.formatAlarmReason(data);
          this.addLog(`舱内环境越限告警触发 (${reasonStr})`, 'alarm');
        }
        if (data.last_key && data.last_key !== 'NONE') {
          this.prevLastKey = data.last_key;
        }
        if (data.fan_speed !== undefined) {
          this.prevFanSpeed = data.fan_speed;
        }
        this.prevAlarmActive = isAlarmActive;
        this.hasInitializedState = true;
      } else {
        // 状态跳变检测：告警触发
        if (isAlarmActive && !this.prevAlarmActive) {
          const reasonStr = this.formatAlarmReason(data);
          this.addLog(`舱内环境越限告警触发 (${reasonStr})`, 'alarm');
        } else if (!isAlarmActive && this.prevAlarmActive) {
          // 状态跳变检测：告警解除恢复
          this.addLog('舱内环境恢复正常安全阈值', 'recovery');
        }
        this.prevAlarmActive = isAlarmActive;
      }

      // ================= 2. 物理实体按键交互流水检测 =================
      if (data.last_key && data.last_key !== 'NONE' && data.last_key !== '') {
        const keyChanged = data.last_key !== this.prevLastKey;
        const fanSpeedChanged = data.last_key === 'K4' && data.fan_speed !== undefined && data.fan_speed !== this.prevFanSpeed;

        if (keyChanged || fanSpeedChanged) {
          let keyDesc = '';
          if (data.last_key === 'K3') {
            keyDesc = '实体消警与复位生效';
          } else if (data.last_key === 'K4') {
            keyDesc = `单击循环调速 -> 档位 L${data.fan_speed !== undefined ? data.fan_speed : 'AUTO'}`;
          } else if (data.last_key === 'K5') {
            keyDesc = '声光与排烟自检启动 (长按1.2s)';
          } else if (data.last_key === 'K6') {
            keyDesc = 'I2C0物理总线动态重扫 (长按3.0s)';
          } else {
            keyDesc = '实体按键操作';
          }
          this.addLog(`物理按键触发: ${data.last_key} (${keyDesc})`, 'key');
          this.prevLastKey = data.last_key;
          if (data.fan_speed !== undefined) {
            this.prevFanSpeed = data.fan_speed;
          }
        }
      } else if (data.last_key === 'NONE') {
        this.prevLastKey = 'NONE';
      }

    } else {
      // 获取失败，切换为离线快照
      this.isConnected = false;
      this.isCached = true;
    }
    callback();
  }

  public async sendMotorCommand(turnOn: boolean): Promise<boolean> {
    const ok = await HttpUtil.sendCommand('motor', turnOn ? 'on' : 'off');
    if (ok) {
      this.addLog(`下发电机指令: ${turnOn ? '启动排风电机' : '停止排风电机'}`, 'cmd');
    } else {
      this.addLog(`电机控制指令下发失败`, 'alarm');
    }
    return ok;
  }

  public async sendFanSpeedCommand(speed: number): Promise<boolean> {
    const actionMap: Record<number, string> = {
      0: 'speed_0',
      1: 'speed_1',
      2: 'speed_2',
      3: 'speed_3',
      4: 'auto'
    };
    const action = actionMap[speed] || 'auto';
    const ok = await HttpUtil.sendCommand('fan', action);
    if (ok) {
      this.addLog(`下发调速指令: 档位 L${speed} (${action})`, 'cmd');
    } else {
      this.addLog(`风机调速指令下发失败`, 'alarm');
    }
    return ok;
  }

  public async sendLedCommand(turnOn: boolean): Promise<boolean> {
    const ok = await HttpUtil.sendCommand('led', turnOn ? 'on' : 'off');
    if (ok) {
      this.isLedOn = turnOn;
      this.telemetry.alarm_on = turnOn;
      this.addLog(`下发照明指令: ${turnOn ? '点亮 PA5 照明/告警灯' : '熄灭 PA5 照明/告警灯'}`, 'cmd');
    } else {
      this.addLog(`LED 照明控制指令下发失败`, 'alarm');
    }
    return ok;
  }

  public async sendRebootCommand(): Promise<boolean> {
    const ok = await HttpUtil.sendCommand('system', 'reboot');
    if (ok) {
      this.addLog('下发重启指令: 远程重启主控微处理器 (RebootDevice)', 'warn');
    } else {
      this.addLog('远程系统重启指令下发失败', 'alarm');
    }
    return ok;
  }

  public async sendMuteCommand(): Promise<boolean> {
    const ok = await HttpUtil.sendCommand('alarm', 'ack');
    if (ok) {
      this.addLog('下发消警指令: 确认告警并静音复位', 'cmd');
    } else {
      this.addLog('应急消警指令下发失败', 'alarm');
    }
    return ok;
  }

  public addLog(msg: string, level: 'info' | 'warn' | 'alarm' | 'cmd' | 'key' | 'recovery' = 'info', customTs?: string) {
    let ts = customTs;
    if (!ts) {
      const now = new Date();
      const hh = String(now.getHours()).padStart(2, '0');
      const mm = String(now.getMinutes()).padStart(2, '0');
      const ss = String(now.getSeconds()).padStart(2, '0');
      ts = `${hh}:${mm}:${ss}`;
    }
    this.eventLogs.unshift(new EventLogItem(this.logSeq++, ts, msg, level));
    if (this.eventLogs.length > 30) {
      this.eventLogs.pop();
    }
  }
}
