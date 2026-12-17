import { Constants } from '../common/Constants';
import { EventLogItem } from '../model/TelemetryModel';

/**
 * 测控事件实时流水组件（纯矢量航天数字孪生终端格式）
 */
@Component
export struct EventLogView {
  @Prop logs: EventLogItem[];

  // 获取级别对应的文本标签
  private getLevelTag(level: string): string {
    if (level === 'alarm') {
      return '[ALERT]';
    }
    if (level === 'recovery') {
      return '[RECOVERY]';
    }
    if (level === 'key') {
      return '[KEY]';
    }
    if (level === 'cmd') {
      return '[CMD]';
    }
    if (level === 'warn') {
      return '[WARN]';
    }
    return '[INFO]';
  }

  // 获取级别对应的高亮颜色
  private getLevelColor(level: string): string {
    if (level === 'alarm') {
      return Constants.COLOR_RED;
    }
    if (level === 'recovery') {
      return Constants.COLOR_GREEN;
    }
    if (level === 'key') {
      return '#38BDF8';
    }
    if (level === 'cmd') {
      return '#C084FC';
    }
    if (level === 'warn') {
      return Constants.COLOR_YELLOW;
    }
    return Constants.COLOR_CYAN;
  }

  // 获取级别对应的左侧重点标识边框色
  private getBorderColor(level: string): string {
    if (level === 'alarm') {
      return '#EF4444';
    }
    if (level === 'recovery') {
      return '#10B981';
    }
    if (level === 'key') {
      return '#0284C7';
    }
    if (level === 'cmd') {
      return '#9333EA';
    }
    if (level === 'warn') {
      return '#D97706';
    }
    return '#0891B2';
  }

  private getItemBgColor(level: string): string {
    if (level === 'alarm') {
      return '#220910';
    }
    if (level === 'recovery') {
      return '#051A10';
    }
    if (level === 'key') {
      return '#061628';
    }
    if (level === 'cmd') {
      return '#180B2B';
    }
    if (level === 'warn') {
      return '#201505';
    }
    return '#060D1A';
  }

  private getMessageColor(level: string): string {
    if (level === 'alarm') {
      return '#FECDD3';
    }
    if (level === 'recovery') {
      return '#A7F3D0';
    }
    if (level === 'key') {
      return '#BAE6FD';
    }
    if (level === 'cmd') {
      return '#E9D5FF';
    }
    if (level === 'warn') {
      return '#FDE68A';
    }
    return Constants.COLOR_WHITE;
  }

  build() {
    Column({ space: 6 }) {
      Row() {
        Row({ space: 6 }) {
          Image($r('app.media.ic_terminal'))
            .width(14)
            .height(14)

          Text('测控事件实时流水')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(Constants.COLOR_WHITE)
        }

        Text(`TELEMETRY BUS // ${this.logs.length} RECS`)
          .fontSize(9)
          .fontColor(Constants.COLOR_MUTED)
          .fontFamily('monospace')
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      // 流水列表 (支持滑动并以 130 高度舒适展示多条事件流水)
      List({ space: 4 }) {
        ForEach(this.logs, (item: EventLogItem) => {
          ListItem() {
            Row({ space: 6 }) {
              Text(`[${item.timestamp}]`)
                .fontSize(9)
                .fontColor(Constants.COLOR_MUTED)
                .fontFamily('monospace')

              Text(this.getLevelTag(item.level))
                .fontSize(8)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.getLevelColor(item.level))
                .fontFamily('monospace')

              Text(item.message)
                .fontSize(10)
                .fontColor(this.getMessageColor(item.level))
                .fontFamily('monospace')
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor(this.getItemBgColor(item.level))
            .borderRadius(3)
            .border({
              width: { left: 2.5 },
              color: this.getBorderColor(item.level)
            })
          }
        })
      }
      .width('100%')
      .height(130)
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#0A112299')
    .borderRadius(6)
    .border({ width: 1, color: '#1B2A4A' })
  }
}
