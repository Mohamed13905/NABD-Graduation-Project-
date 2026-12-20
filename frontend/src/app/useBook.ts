import { useNavigate } from 'react-router-dom';
import { toast } from '../components/ui';
import { useLang } from '../i18n';
import { useAuth } from './auth';

/** Opens the booking window. Only patients can book. */
export function useBook() {
  const { t } = useLang();
  const { user } = useAuth();
  const navigate = useNavigate();
  return (query = '') => {
    if (user && user.role !== 'Patient') toast(t('You do not have access to this.'));
    else void navigate(`/book${query}`);
  };
}
