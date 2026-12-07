package io.github.summers_aaron.halo3;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.pm.PackageInstaller;
import android.os.Bundle;

public final class InstallResultActivity extends Activity {
    @SuppressWarnings("deprecation") // The typed overload was added in API 33.
    private static Intent confirmation(Intent result) {
        if (android.os.Build.VERSION.SDK_INT >= 33) return result.getParcelableExtra(Intent.EXTRA_INTENT, Intent.class);
        return result.getParcelableExtra(Intent.EXTRA_INTENT);
    }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        Intent result = getIntent();
        int status = result.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            Intent confirmation = confirmation(result);
            if (confirmation != null) startActivity(confirmation);
        } else if (status != PackageInstaller.STATUS_SUCCESS && status != PackageInstaller.STATUS_FAILURE_ABORTED) {
            new AlertDialog.Builder(this).setTitle("Update could not be installed")
                    .setMessage(result.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE))
                    .setPositiveButton("Close", (dialog, which) -> finish()).setOnCancelListener(dialog -> finish()).show();
            return;
        }
        finish();
    }
}
