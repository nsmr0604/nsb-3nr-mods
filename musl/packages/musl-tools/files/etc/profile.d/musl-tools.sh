# musl static tools (/opt) - added by musl-tools package
case ":$PATH:" in
  *:/opt/bin:*) ;;
  *) PATH=/opt/bin:/opt/sbin:$PATH; export PATH ;;
esac
