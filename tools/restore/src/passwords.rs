//! Passwords in /etc/shadow: the restored system gets the present ones.

use std::io::Write;
use std::os::unix::fs::{MetadataExt, OpenOptionsExt};
use std::path::Path;
use std::{fs, io};

/// The field `index` of the line of `name`, in passwd or shadow.
fn field<'a>(text: &'a str, name: &str, index: usize) -> Option<&'a str> {
    text.lines().find(|line| line.split(':').next() == Some(name))?.split(':').nth(index)
}

/// `old_shadow` with the password, and the day of its change, of every account that exists in both
/// systems. The same name with another uid is another account.
pub fn merge(shadow: &str, passwd: &str, old_shadow: &str, old_passwd: &str) -> String {
    let line = |line: &str| -> String {
        let mut fields: Vec<&str> = line.split(':').collect();
        let name = fields[0];
        let same = field(passwd, name, 2).is_some_and(|uid| field(old_passwd, name, 2) == Some(uid));
        if let (true, 9, Some(hash), Some(day)) =
            (same, fields.len(), field(shadow, name, 1), field(shadow, name, 2))
        {
            fields[1] = hash;
            fields[2] = day;
        }
        fields.join(":") + "\n"
    };
    old_shadow.lines().map(line).collect()
}

/// Replaces the file in one step, with the same owner and mode.
pub fn write(path: &Path, text: &str) -> io::Result<()> {
    let old = fs::metadata(path)?;
    let new = path.with_extension("aevum-new");
    let _ = fs::remove_file(&new);
    let mut file = fs::OpenOptions::new().write(true).create_new(true).mode(0o600).open(&new)?;
    file.write_all(text.as_bytes())?;
    std::os::unix::fs::fchown(&file, Some(old.uid()), Some(old.gid()))?;
    file.set_permissions(old.permissions())?;
    file.sync_all()?;
    fs::rename(&new, path)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_accounts_in_both() {
        let passwd = "root:x:0:0::/root:/bin/bash\nanna:x:1000:1000::/home/anna:/bin/bash\nuj:x:1002:1002::/home/uj:/bin/bash\nbela:x:1005:1005::/home/bela:/bin/bash\n";
        let shadow = "root:R2:200::::::\nanna:A2:201:0:99999:7:::\nuj:U:202:0:99999:7:::\nbela:B2:203:0:99999:7:::\n";
        let old_passwd = "root:x:0:0::/root:/bin/bash\nanna:x:1000:1000::/home/anna:/bin/bash\nbela:x:1001:1001::/home/bela:/bin/bash\nregi:x:1003:1003::/home/regi:/bin/bash\n";
        let old_shadow = "root:R1:100::::::\nanna:A1:101:0:90:7:::\nbela:B1:102:0:99999:7:::\nregi:G1:103:0:99999:7:::\n";
        assert_eq!(
            merge(shadow, passwd, old_shadow, old_passwd),
            "root:R2:200::::::\nanna:A2:201:0:90:7:::\nbela:B1:102:0:99999:7:::\nregi:G1:103:0:99999:7:::\n"
        );
        // A damaged present system changes nothing.
        assert_eq!(merge("", "", old_shadow, old_passwd), old_shadow);
    }

    #[test]
    fn write_keeps_the_mode() {
        let path = std::env::temp_dir().join(format!("aevum-restore-shadow-{}", std::process::id()));
        fs::write(&path, "a").unwrap();
        fs::set_permissions(&path, std::os::unix::fs::PermissionsExt::from_mode(0o640)).unwrap();
        write(&path, "b").unwrap();
        assert_eq!(fs::read_to_string(&path).unwrap(), "b");
        assert_eq!(fs::metadata(&path).unwrap().mode() & 0o777, 0o640);
        fs::remove_file(&path).unwrap();
    }
}
