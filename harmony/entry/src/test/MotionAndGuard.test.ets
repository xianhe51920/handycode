import { describe, expect, it } from '@ohos/hypium';
import { AppTheme } from '../main/ets/common/AppTheme';
import { SwitchMotion } from '../main/ets/common/SwitchMotion';
import { TaobaoLoadGuard } from '../main/ets/common/TaobaoLoadGuard';

function near(a: number, b: number): boolean {
  return Math.abs(a - b) < 0.001;
}

export default function motionAndGuardTest(): void {
  describe('MotionAndGuardSuite', () => {
    it('computes_four_tab_switch_geometry_velocity_and_scrubbing', 0, () => {
      const motion = new SwitchMotion(0, 4);
      motion.drag(0, -140, 400);
      expect(near(motion.position, 0.35)).assertTrue();
      expect(motion.target(false)).assertEqual(0);
      expect(motion.selected).assertEqual(0);

      motion.drag(0, -200, 400);
      expect(motion.target(false)).assertEqual(0);
      motion.drag(0, -201, 400);
      expect(motion.target(false)).assertEqual(1);
      expect(motion.target(true)).assertEqual(0);

      motion.commit(1);
      expect(motion.selected).assertEqual(1);
      expect(motion.position).assertEqual(1);

      for (let step = 0; step <= 20; step++) {
        motion.setPosition(step / 20);
        expect(near(motion.offset(1, 400) - motion.offset(0, 400), 400)).assertTrue();
      }

      motion.commit(0);
      motion.setPosition(0.2);
      expect(motion.targetWithVelocity(false, -800, -30)).assertEqual(1);
      expect(motion.targetWithVelocity(false, -599, -30)).assertEqual(0);
      expect(motion.targetWithVelocity(false, -1200, -10)).assertEqual(0);
      expect(motion.targetWithVelocity(true, -1200, -100)).assertEqual(0);

      const fourTab = new SwitchMotion(1, 4);
      expect(fourTab.pageCount).assertEqual(4);
      fourTab.drag(1, -240, 400);
      expect(near(fourTab.position, 1.6)).assertTrue();
      expect(fourTab.target(false)).assertEqual(2);
      fourTab.scrub(0, 270, 100);
      expect(near(fourTab.position, 2.7)).assertTrue();
      expect(fourTab.target(false)).assertEqual(3);
      expect(SwitchMotion.durationMs(1)).assertEqual(320);
    });

    it('tracks_taobao_foreground_timeout_without_counting_background_time', 0, () => {
      const guard = new TaobaoLoadGuard();
      guard.begin();
      expect(guard.delay(0)).assertEqual(-1);
      guard.resume(100);
      guard.begin();
      guard.resume(10100);
      expect(guard.delay(10100)).assertEqual(20000);
      guard.pause(10100);
      expect(guard.delay(70100)).assertEqual(-1);
      guard.resume(70100);
      expect(guard.delay(90099)).assertEqual(1);
      expect(guard.delay(90100)).assertEqual(0);
      guard.stop();
      expect(guard.delay(120100)).assertEqual(-1);
      guard.begin();
      guard.resume(120100);
      expect(guard.delay(120100)).assertEqual(30000);
    });

    it('provides_distinct_light_and_dark_theme_tokens', 0, () => {
      expect(AppTheme.bg(false)).assertEqual('#F7F8FB');
      expect(AppTheme.bg(true)).assertEqual('#0F1218');
      expect(AppTheme.surface(false)).assertEqual('#FFFFFF');
      expect(AppTheme.surface(true)).assertEqual('#181C24');
    });
  });
}
