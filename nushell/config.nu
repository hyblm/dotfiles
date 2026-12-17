$env.config = {
  show_banner: false
  hooks: {
    pre_prompt: [{ ||

      if (which direnv | is-empty) {
        return
      }
      direnv export json | from json | default {} | load-env
      if 'ENV_CONVERSIONS' in $env and 'PATH' in $env.ENV_CONVERSIONS {
        $env.PATH = do $env.ENV_CONVERSIONS.PATH.from_string $env.PATH
      }

    }]
  }
}

def --env y [...args] {
	let tmp = (mktemp -t "yazi-cwd.XXXXXX")
	yazi ...$args --cwd-file $tmp
	let cwd = (open $tmp)
	if $cwd != "" and $cwd != $env.PWD {
		cd $cwd
	}
	rm -fp $tmp
}

def --env gxc [repo:string] {
  git clone $"git@github.com:hyblm/($repo).git"
  cd $repo
}

def --env jc [repo:string] {
  jj git clone $"git@github.com:hyblm/($repo).git"
  cd $repo
}

mkdir ($nu.data-dir | path join "vendor/autoload")
starship init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")
source ~/.zoxide.nu

{{#if dotter.windows}}
use 'C:\Users\hybl\AppData\Roaming\dystroy\broot\config\launcher\nushell\br' *

# Seed the work profile without requiring Windows symlink privileges.
def --wrapped tf [...args: string] {
  let pi_home = ($nu.home-dir | path join '.pi')
  let work = ($pi_home | path join 'work')
  mkdir $work
  for resource in [settings.json keybindings.json extensions themes] {
    let source = ($pi_home | path join 'agent' $resource)
    let target = ($work | path join $resource)
    if ($source | path exists) and not ($target | path exists) {
      cp --recursive $source $target
    }
  }
  ^pi --agent-dir $work ...$args
}
{{/if}}

{{#if dotter.linux}}
use '/home/matyas/.config/broot/launcher/nushell/br' *
{{/if}}
