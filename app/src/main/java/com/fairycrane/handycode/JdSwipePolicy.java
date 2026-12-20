package com.fairycrane.handycode;

/** Keeps the pager away from JD's official login document while it owns the screen. */
public final class JdSwipePolicy {
    private JdSwipePolicy() {}

    /**
     * The slider CAPTCHA is rendered inside the login WebView and consumes
     * horizontal touch moves itself. Waiting for a separate CAPTCHA signal is
     * too late: the pager can already have claimed the drag. Protect the whole
     * login flow instead; ordinary JD pages keep normal page switching.
     */
    public static boolean blocksPageSwipe(boolean identityLoginOpen, boolean orderLoginVisible) {
        return identityLoginOpen || orderLoginVisible;
    }
}
