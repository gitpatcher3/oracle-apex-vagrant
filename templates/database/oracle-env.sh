export ORACLE_BASE=/opt/oracle
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree
export ORACLE_SID=FREE
export ORACLE_PDB=FREEPDB1
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export SQLCL_HOME=/opt/oracle/sqlcl
export APEX_HOME=/opt/oracle/apex
export ORDS_HOME=/opt/oracle/ords/product
export ORDS_CONFIG=/opt/oracle/ords/config
for path_dir in "$ORDS_HOME/bin" "$JAVA_HOME/bin" "$ORACLE_HOME/bin" "$SQLCL_HOME/bin"; do
    case ":$PATH:" in
        *":$path_dir:"*) ;;
        *) PATH="$path_dir:$PATH" ;;
    esac
done
export PATH
unset path_dir
