import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PotRepository } from '../service/PotRepository';
import { RecordRepository } from '../service/RecordRepository';

const TAG = 'HuJi.FormAbility';
const DOMAIN = 0x0002;

interface FormData {
  potName: string;
  potShape: string;
  potClay: string;
  streak: number;
  totalRecords: number;
  todayChecked: boolean;
  greeting: string;
}

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    hilog.info(DOMAIN, TAG, 'onAddForm');
    PotRepository.getInstance().init(this.context);
    RecordRepository.getInstance().init(this.context);
    return formBindingData.createFormBindingData(this.buildData());
  }

  onCastToNormalForm(formId: string): void {}

  onUpdateForm(formId: string): void {
    hilog.info(DOMAIN, TAG, 'onUpdateForm');
    formProvider.updateForm(formId, formBindingData.createFormBindingData(this.buildData()))
      .catch((e: Error) => hilog.error(DOMAIN, TAG, 'updateForm err %{public}s', e.message));
  }

  onFormEvent(formId: string, message: string): void {
    hilog.info(DOMAIN, TAG, 'onFormEvent: ' + message);
  }

  onRemoveForm(formId: string): void {}

  onAcquireFormState(want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }

  private buildData(): FormData {
    const pots = PotRepository.getInstance().list();
    const pot = pots.length > 0 ? pots[0] : null;
    const streak = RecordRepository.getInstance().computeStreak();
    const total = RecordRepository.getInstance().countAll();
    const todayChecked = pot ? RecordRepository.getInstance().hasTodayRecordOfPot(pot.id) : false;
    return {
      potName: pot?.name ?? '还没有壶',
      potShape: pot?.shape ?? '',
      potClay: pot?.clay ?? '',
      streak: streak,
      totalRecords: total,
      todayChecked: todayChecked,
      greeting: this.greetingNow()
    };
  }

  private greetingNow(): string {
    const h = new Date().getHours();
    if (h < 11) return '晨起一壶';
    if (h < 14) return '午后一盏';
    if (h < 18) return '下午茶时';
    return '夜来听雨';
  }
}
