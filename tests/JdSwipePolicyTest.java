import com.fairycrane.handycode.JdSwipePolicy;

public class JdSwipePolicyTest {
    public static void main(String[] args) {
        if (JdSwipePolicy.blocksPageSwipe(false, false)) {
            throw new AssertionError("Normal JD browsing must keep horizontal page switching");
        }
        if (!JdSwipePolicy.blocksPageSwipe(true, false)) {
            throw new AssertionError("Identity-code login must own horizontal gestures");
        }
        if (!JdSwipePolicy.blocksPageSwipe(false, true)) {
            throw new AssertionError("Order login and its slider CAPTCHA must own horizontal gestures");
        }
        if (!JdSwipePolicy.blocksPageSwipe(true, true)) {
            throw new AssertionError("Every active JD login surface must own horizontal gestures");
        }
        System.out.println("JD login swipe hand-off checks passed");
    }
}
