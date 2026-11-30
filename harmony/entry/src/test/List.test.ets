import urlPolicyTest from './UrlPolicy.test';
import pddBundleAdapterTest from './PddBundleAdapter.test';
import motionAndGuardTest from './MotionAndGuard.test';

export default function testsuite(): void {
  urlPolicyTest();
  pddBundleAdapterTest();
  motionAndGuardTest();
}
