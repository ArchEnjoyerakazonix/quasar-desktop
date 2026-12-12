#include <sys/prctl.h>
#include <signal.h>
#include <unistd.h>
#include <stdio.h>

/**
 * pdeathsig_wrapper - Zero-Orphan Subprocess Execution Helper
 *
 * Sets PR_SET_PDEATHSIG so that the Linux kernel automatically delivers SIGTERM
 * to the child process the instant the parent process terminates.
 */
int main(int argc, char *argv[]) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <command> [args...]\n", argv[0]);
        return 1;
    }

    // 1. Ask kernel to send SIGTERM to this process when parent dies
    if (prctl(PR_SET_PDEATHSIG, SIGTERM) == -1) {
        perror("prctl(PR_SET_PDEATHSIG)");
        return 1;
    }

    // 2. Race condition guard: Check if parent died before prctl was registered
    if (getppid() == 1) {
        return 0; // Parent already terminated; exit immediately
    }

    // 3. Replace process image with target command
    execvp(argv[1], &argv[1]);

    perror("execvp");
    return 1;
}
